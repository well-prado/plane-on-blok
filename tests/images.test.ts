// Images the way Plane's web app sends and shows them: named, sent, confirmed, then read
// from the address the page builds. In a description, a project's cover, a workspace's logo, and a
// person's avatar and cover.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/images.test.ts
import assert from "node:assert/strict";
import { hashPassword } from "../lib/session/session.ts";
import { startPlane } from "./plane-server.ts";

const plane = await startPlane({ issues: 1 });
const { base, token, call, slug, projectId, sql } = plane;
const answer = async (status: number, method: string, path: string, body?: unknown, as?: string) => {
  const r = await call(method, path, body, as);
  assert.equal(r.status, status, `${method} ${path}: ${r.status} ${r.text}`);
  return r.json;
};
const PNG = Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==", "base64");
const A = `/api/assets/v2/workspaces/${slug}`;
const IN_PROJECT = `${A}/projects/${projectId}`;
const OWN = "/api/assets/v2/user-assets";

/** Names an image and sends its bytes, as the web app's file service does. */
const send = async (to: string, entity_type: string, entity_identifier = "", as = token) => {
  const named = await answer(201, "POST", `${to}/`, { entity_type, entity_identifier, name: "shot.png", type: "image/png", size: PNG.length }, as);
  assert.equal(named.is_uploaded, false);
  const form = new FormData();
  form.append("file", new File([PNG], "shot.png", { type: "image/png" }));
  const r = await fetch(`${base}${named.upload_data.url}`, { method: "POST", headers: { authorization: `Bearer ${as}` }, body: form });
  assert.equal(r.status, 204, await r.text());
  return named as { asset_id: string; asset_url: string };
};
const shown = async (path: string, disposition = "inline", as = token) => {
  const r = await fetch(`${base}${path}`, { headers: { authorization: `Bearer ${as}` } });
  assert.equal(r.status, 200, `${path}: ${r.status}`);
  assert.equal(r.headers.get("content-type"), "image/png", path);
  assert.ok(r.headers.get("content-disposition")!.startsWith(disposition), path);
  assert.ok(Buffer.from(await r.arrayBuffer()).equals(PNG), path);
};

try {
  const tokens: Record<string, string> = {};
  for (const name of ["eve", "bob"]) {
    const id = crypto.randomUUID();
    await sql`INSERT INTO users (id, email, username, password_hash) VALUES (${id}, ${`${name}@acme.dev`}, ${name}, ${hashPassword(`${name}-password`)})`;
    if (name === "eve") await sql`INSERT INTO workspace_members (id, workspace_id, user_id, role) SELECT ${crypto.randomUUID()}, id, ${id}, 15 FROM workspaces WHERE slug = ${slug}`;
    tokens[name] = (await answer(200, "POST", "/auth/sign-in", { email: `${name}@acme.dev`, password: `${name}-password` })).access_token;
  }

  // An image in a description.
  const { asset_id: image } = await send(IN_PROJECT, "ISSUE_DESCRIPTION", plane.issues[0].id);
  await answer(204, "PATCH", `${IN_PROJECT}/${image}/`);
  await shown(`${IN_PROJECT}/${image}/`);
  await shown(`${IN_PROJECT}/${image}/`, "inline", tokens.eve);
  await shown(`${IN_PROJECT}/download/${image}/`, "attachment");
  await shown(`${A}/${image}/`);
  await shown(`${A}/download/${image}/`, "attachment");
  await answer(404, "GET", `${IN_PROJECT}/${image}/`, undefined, tokens.bob);
  await answer(404, "GET", `/api/assets/v2/static/${image}/`);
  assert.deepEqual(await answer(200, "GET", `/api/workspaces/${slug}/projects/${projectId}/issues/${plane.issues[0].id}/issue-attachments`), [], "It is not an attachment");
  const other = (await answer(201, "POST", `/api/workspaces/${slug}/projects`, { identifier: "OTHER", name: "Other" })).id;
  await answer(404, "GET", `${A}/projects/${other}/${image}/`);
  const copy = await answer(200, "POST", `${A}/duplicate-assets/${image}/`, { entity_type: "ISSUE_DESCRIPTION", project_id: other });
  await shown(`${A}/projects/${other}/${copy.asset_id}/`);
  await answer(204, "DELETE", `${IN_PROJECT}/${image}/`);
  await answer(404, "GET", `${IN_PROJECT}/${image}/`);
  assert.equal((await answer(200, "GET", `${A}/check/${image}/`)).exists, false);
  await answer(200, "POST", `${A}/restore/${image}/`);
  await shown(`${IN_PROJECT}/${image}/`);

  // A project's cover: of one that exists, and of one being created, which it joins afterwards.
  const project = async (id: string) => (await answer(200, "GET", `/api/workspaces/${slug}/projects/${id}`)).cover_image_url;
  assert.equal(await project(projectId), null);
  const cover = await send(A, "PROJECT_COVER", projectId);
  await answer(204, "PATCH", `${A}/${cover.asset_id}/`);
  assert.equal(await project(projectId), cover.asset_url);
  await shown(cover.asset_url, "inline", tokens.bob);
  await answer(200, "PATCH", `/api/workspaces/${slug}/projects/${projectId}`, { cover_image: null, cover_image_url: null });
  assert.equal(await project(projectId), null);
  const early = await send(A, "PROJECT_COVER");
  await answer(204, "PATCH", `${A}/${early.asset_id}/`);
  await answer(204, "POST", `${A}/projects/${other}/${other}/bulk/`, { asset_ids: [early.asset_id] }, tokens.eve);
  assert.equal(await project(other), null, "Only its sender places it");
  await answer(204, "POST", `${A}/projects/${other}/${other}/bulk/`, { asset_ids: [early.asset_id] });
  assert.equal(await project(other), early.asset_url);
  await answer(204, "POST", `${IN_PROJECT}/${projectId}/bulk/`, { asset_ids: [early.asset_id] });
  assert.deepEqual([await project(projectId), await project(other)], [null, early.asset_url], "It stays with its project");
  await answer(422, "POST", `${IN_PROJECT}/${projectId}/bulk/`, { asset_ids: [] });

  // A workspace's logo is for an admin.
  const logo = async () => (await answer(200, "GET", `/api/workspaces/${slug}`)).logo_url;
  const eves = await send(A, "WORKSPACE_LOGO", "", tokens.eve);
  await answer(404, "PATCH", `${A}/${eves.asset_id}/`, undefined, tokens.eve);
  const ours = await send(A, "WORKSPACE_LOGO");
  await answer(204, "PATCH", `${A}/${ours.asset_id}/`);
  assert.equal(await logo(), ours.asset_url);
  await shown(ours.asset_url);
  await answer(404, "DELETE", `${A}/${ours.asset_id}/`, undefined, tokens.eve);
  await answer(204, "DELETE", `${A}/${ours.asset_id}/`);
  await answer(200, "PATCH", `/api/workspaces/${slug}`, { logo_url: "" });
  assert.equal(await logo(), null);

  // A person's avatar and cover, for one who has no workspace.
  const me = async () => answer(200, "GET", "/api/users/me", undefined, tokens.bob);
  const avatar = await send(OWN, "USER_AVATAR", "", tokens.bob);
  await answer(404, "PATCH", `${OWN}/${avatar.asset_id}/`, undefined, tokens.eve);
  await answer(204, "PATCH", `${OWN}/${avatar.asset_id}/`, undefined, tokens.bob);
  const back = await send(OWN, "USER_COVER", "", tokens.bob);
  await answer(204, "PATCH", `${OWN}/${back.asset_id}/`, undefined, tokens.bob);
  assert.deepEqual([(await me()).avatar_url, (await me()).cover_image_url], [avatar.asset_url, back.asset_url]);
  await shown(avatar.asset_url);
  assert.equal((await fetch(`${base}${avatar.asset_url}`)).status, 401);
  await answer(200, "PATCH", "/api/users/me", { first_name: "Bob", avatar_url: "javascript:alert(1)" }, tokens.bob);
  assert.equal((await me()).avatar_url, avatar.asset_url);
  await answer(404, "DELETE", `${OWN}/${avatar.asset_id}/`, undefined, tokens.eve);
  await answer(204, "DELETE", `${OWN}/${avatar.asset_id}/`, undefined, tokens.bob);
  await answer(200, "PATCH", "/api/users/me", { avatar_url: "" }, tokens.bob);
  assert.deepEqual([(await me()).avatar_url, (await me()).cover_image_url], [null, back.asset_url]);

  // Never confirmed without its bytes, and not named when too large.
  const { asset_id: waiting } = await answer(201, "POST", `${IN_PROJECT}/`, { entity_type: "ISSUE_DESCRIPTION", name: "a.png", type: "image/png", size: 3 });
  await answer(404, "PATCH", `${IN_PROJECT}/${waiting}/`);
  await answer(404, "GET", `${IN_PROJECT}/${waiting}/`);
  await answer(400, "POST", `${IN_PROJECT}/`, { name: "a.png", type: "image/png", size: 5242881 });
  console.log("ok images");
} finally {
  await plane.stop();
}
