// A work item's files the way Plane's web app sends them: announced, sent, confirmed.
// And deleting them, on the route the web app calls and on Plane's older one: for who
// sent the file or an admin, only from its own work item, and gone from every list and download.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/attachments.test.ts
import assert from "node:assert/strict";
import { hashPassword } from "../lib/session/session.ts";
import { startPlane } from "./plane-server.ts";

const plane = await startPlane({ issues: 2 });
const { base, token, call, slug, projectId, issues, sql } = plane;
const [first, second] = issues.map((i) => i.id);
const answer = async (status: number, method: string, path: string, body?: unknown, as?: string) => {
  const r = await call(method, path, body, as);
  assert.equal(r.status, status, `${method} ${path}: ${r.status} ${r.text}`);
  return r.json;
};
const P = `/api/workspaces/${slug}/projects/${projectId}/issues`;
const V2 = `/api/assets/v2/workspaces/${slug}/projects/${projectId}/issues`;
const upload = async (as?: string): Promise<string> =>
  (await answer(201, "POST", `${P}/${first}/issue-attachments`, { name: "a.txt", type: "text/plain", content: "a" }, as)).id;
const listed = async (): Promise<string[]> => (await answer(200, "GET", `${P}/${first}/issue-attachments`)).map((a: { id: string }) => a.id);

try {
  // Eve is a member of the workspace, not an admin; Bob is nobody there.
  const tokens: Record<string, string> = {};
  for (const name of ["eve", "bob"]) {
    const id = crypto.randomUUID();
    await sql`INSERT INTO users (id, email, username, password_hash) VALUES (${id}, ${`${name}@acme.dev`}, ${name}, ${hashPassword(`${name}-password`)})`;
    if (name === "eve") await sql`INSERT INTO workspace_members (id, workspace_id, user_id, role) SELECT ${crypto.randomUUID()}, id, ${id}, 15 FROM workspaces WHERE slug = ${slug}`;
    tokens[name] = (await answer(200, "POST", "/auth/sign-in", { email: `${name}@acme.dev`, password: `${name}-password` })).access_token;
  }

  for (const route of [(issue: string, id: string) => `${V2}/${issue}/attachments/${id}`, (issue: string, id: string) => `${P}/${issue}/issue-attachments/${id}`]) {
    const ada = await upload();
    await answer(403, "DELETE", route(first, ada), undefined, tokens.eve);
    await answer(403, "DELETE", route(first, ada), undefined, tokens.bob);
    await answer(404, "DELETE", route(second, ada));
    await answer(404, "DELETE", route(first, "zzz"));
    assert.deepEqual(await listed(), [ada]);
    await answer(200, "GET", `/api/assets/v2/download/${ada}`);

    await answer(204, "DELETE", `${route(first, ada)}/`); // the web app ends its paths with a slash
    assert.deepEqual(await listed(), []);
    await answer(404, "GET", `/api/assets/v2/download/${ada}`);
    await answer(404, "DELETE", route(first, ada));

    const eves = await upload(tokens.eve);
    await answer(204, "DELETE", route(first, eves), undefined, tokens.eve);
    const other = await upload(tokens.eve);
    await answer(204, "DELETE", route(first, other)); // Ada is an admin
    assert.deepEqual(await listed(), []);
  }

  // The web app's upload: its name, type and size, then the bytes to the address in the answer, then a confirmation.
  const send = (url: string, text: string, as = token) => {
    const form = new FormData();
    form.append("file", new File([text], "Relatório final.txt", { type: "text/plain" }));
    return fetch(`${base}${url}`, { method: "POST", headers: { authorization: `Bearer ${as}` }, body: form });
  };
  const meta = { name: "Relatório final.txt", type: "text/plain", size: 3 };
  const announced = await answer(200, "POST", `${V2}/${first}/attachments/`, meta);
  const { asset_id: id, upload_data, attachment } = announced;
  assert.deepEqual([attachment.id, attachment.attributes.name, attachment.issue_id], [id, meta.name, first]);
  assert.deepEqual(await listed(), [], "Not listed before its bytes arrive");
  await answer(404, "GET", announced.asset_url);
  await answer(404, "PATCH", `${V2}/${first}/attachments/${id}/`);
  assert.equal((await send(upload_data.url, "eve", tokens.eve)).status, 404, "Only its sender fills it");
  assert.equal((await send(upload_data.url, "olá")).status, 204);
  assert.equal((await send(upload_data.url, "again")).status, 404, "Sent once");
  await answer(204, "PATCH", `${V2}/${first}/attachments/${id}/`);
  const [row] = await answer(200, "GET", `${V2}/${first}/attachments/`);
  assert.deepEqual([row.id, row.attributes, row.asset_url, row.created_by], [id, { ...meta, size: 4 }, announced.asset_url, plane.userId]);
  assert.equal(await (await fetch(`${base}${row.asset_url}`, { headers: { authorization: `Bearer ${token}` } })).text(), "olá");
  await answer(204, "DELETE", `${V2}/${first}/attachments/${id}/`);
  assert.deepEqual(await listed(), []);

  await answer(422, "POST", `${V2}/${first}/attachments`, { ...meta, size: 5242881 });
  await answer(404, "POST", `${V2}/zzz/attachments`, meta);
  await answer(403, "POST", `${V2}/${first}/attachments`, meta, tokens.bob);
  console.log("ok attachments");
} finally {
  await plane.stop();
}
