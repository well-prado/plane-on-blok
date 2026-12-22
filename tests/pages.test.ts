// Pages as the web app uses them: lock, archive, move, versions, favorites and who sees what.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/pages.test.ts
import assert from "node:assert/strict";
import { hashPassword } from "../lib/session/session.ts";
import { startPlane } from "./plane-server.ts";

const plane = await startPlane({ issues: 1 });
const { call, slug, projectId, sql } = plane;
const W = `/api/workspaces/${slug}`;
const P = `${W}/projects/${projectId}`;
const answer = async (status: number, method: string, path: string, body?: unknown, as?: string) => {
  const r = await call(method, path, body, as);
  assert.equal(r.status, status, `${method} ${path}: ${r.status} ${r.text}`);
  return r.json;
};

try {
  const bobId = crypto.randomUUID();
  await sql`INSERT INTO users (id, email, username, password_hash) VALUES (${bobId}, 'bob@acme.dev', 'bob', ${hashPassword("bob-password")})`;
  const bob = (await answer(200, "POST", "/auth/sign-in", { email: "bob@acme.dev", password: "bob-password" })).access_token;
  await sql`INSERT INTO workspace_members (id, workspace_id, user_id, role) SELECT gen_random_uuid(), id, ${bobId}, 15 FROM workspaces WHERE slug = ${slug}`;
  await sql`INSERT INTO project_members (id, workspace_id, project_id, user_id, role) SELECT gen_random_uuid(), workspace_id, id, ${bobId}, 15 FROM projects WHERE id = ${projectId}`;
  const label = (await answer(201, "POST", `${P}/issue-labels`, { name: "spec" })).id;
  const G = `${P}/pages`;
  const top = await answer(201, "POST", G, { name: "Top", description_html: "<p>1</p>", labels: [label], access: 0 });
  assert.deepEqual([top.name, top.label_ids, top.access, top.parent], ["Top", [label], 0, null]);
  const child = (await answer(201, "POST", G, { name: "Child", parent: top.id })).id;
  const T = `${G}/${top.id}`;

  // Name, icon, labels and settings change on their own; what an edit leaves out stays.
  const edited = await answer(200, "PATCH", T, { logo_props: { in_use: "emoji" }, view_props: { full_width: true }, labels: [] });
  assert.deepEqual([edited.name, edited.logo_props.in_use, edited.view_props.full_width, edited.label_ids], ["Top", "emoji", true, []]);

  // A locked page refuses edits until it is unlocked.
  await answer(204, "POST", `${T}/lock`);
  await answer(423, "PATCH", T, { name: "x" });
  await answer(204, "DELETE", `${T}/lock`);
  assert.equal((await answer(200, "PATCH", T, { name: "Guide" })).is_locked, false);

  // Only the owner makes a page private, and then only they see it.
  await answer(400, "POST", `${T}/access`, { access: 1 }, bob);
  await answer(400, "PATCH", T, { access: 1 }, bob);
  assert.equal((await answer(200, "PATCH", T, { name: "Guide", access: 0 }, bob)).access, 0);
  await answer(204, "POST", `${T}/access`, { access: 1 });
  await answer(404, "GET", T, undefined, bob);
  await answer(404, "PATCH", T, { name: "x" }, bob);
  await answer(404, "POST", `${T}/duplicate`, undefined, bob);
  assert.deepEqual((await answer(200, "GET", G, undefined, bob)).map((p: any) => p.id), [child]);
  assert.deepEqual(await answer(200, "GET", `${P}/pages-summary`), { public_pages: 1, private_pages: 1, archived_pages: 0 });
  assert.equal((await answer(201, "POST", `${T}/duplicate`)).name, "Guide (Copy)");
  await answer(204, "POST", `${T}/access`, { access: 0 });

  // Favorites show on the page, and leave with the archive.
  await answer(204, "POST", `${P}/favorite-pages/${top.id}`);
  assert.equal((await answer(200, "GET", T)).is_favorite, true);
  await answer(204, "DELETE", `${P}/favorite-pages/${top.id}`);
  assert.equal((await answer(200, "GET", T)).is_favorite, false);
  await answer(204, "POST", `${P}/favorite-pages/${top.id}`);

  // The archive takes the pages below along, and only what is archived is deleted.
  await answer(400, "DELETE", T);
  await answer(403, "POST", `${T}/archive`, undefined, bob);
  assert.ok((await answer(200, "POST", `${T}/archive`)).archived_at);
  assert.deepEqual(await answer(200, "GET", `${W}/user-favorites`), []);
  assert.deepEqual((await answer(200, "GET", `${P}/archived-pages`)).map((p: any) => p.id).toSorted(), [top.id, child].toSorted());
  await answer(204, "DELETE", `${T}/archive`);
  assert.deepEqual(await answer(200, "GET", `${P}/archived-pages`), []);

  // A version brings its text back, and that is a version too.
  await answer(200, "PATCH", `${T}/description`, { description_html: "<p>2</p>" });
  await answer(200, "PATCH", `${T}/description`, { description_html: "<p>3</p>" });
  const versions = await answer(200, "GET", `${T}/versions`);
  const old = versions.find((v: any) => v.description_html === "<p>2</p>" || v.id === versions.at(-1).id).id;
  const text = (await answer(200, "GET", `${T}/versions/${old}`)).description_html;
  await answer(204, "POST", `${T}/lock`);
  await answer(423, "POST", `${T}/versions/${old}/restore`);
  await answer(204, "DELETE", `${T}/lock`);
  assert.equal((await answer(200, "POST", `${T}/versions/${old}/restore`)).description_html, text);
  assert.equal((await answer(200, "GET", `${T}/versions`)).length, versions.length + 1);
  await answer(404, "POST", `${T}/versions/${crypto.randomUUID()}/restore`);

  // To another project: without the first one's labels, and its children stay behind.
  const two = (await answer(201, "POST", `${W}/projects`, { identifier: "TWO" })).id;
  await answer(200, "PATCH", T, { labels: [label] });
  await answer(403, "POST", `${T}/move`, { new_project_id: two }, bob);
  await answer(404, "POST", `${T}/move`, { new_project_id: crypto.randomUUID() });
  const moved = await answer(200, "POST", `${T}/move`, { new_project_id: two });
  assert.deepEqual([moved.id, moved.project_id, moved.label_ids], [top.id, two, []]);
  await answer(404, "GET", T);
  assert.equal((await answer(200, "GET", `${G}/${child}`)).parent, null);
  await answer(200, "POST", `${G}/${child}/archive`);
  await answer(204, "DELETE", `${G}/${child}`);
  await answer(404, "GET", `${G}/${child}`);
  console.log("pages: ok");
} finally {
  await plane.stop();
}
