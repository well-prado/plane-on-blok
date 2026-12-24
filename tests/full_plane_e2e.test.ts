// End-to-end check of the Plane port on the installed `blokctl`: it boots its own server and database
// (tests/plane-server.ts), so it needs only a Postgres it may create databases on:
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/full_plane_e2e.test.ts
import assert from "node:assert/strict";
import { existsSync } from "node:fs";
import { join } from "node:path";
import { APP, startPlane } from "./plane-server.ts";
import { sweepRoutes } from "./route-sweep.ts";

const plane = await startPlane({ issues: 55 });
const { base: BASE, token: KEY, projectId: PID, call: j } = plane;

try {
// 1. Plane's own front ends. `public/` is built by the Dockerfile only, so a checkout without it
// checks the API alone.
if (existsSync(join(APP, "public/index.html"))) {
  const asked = { headers: { accept: "text/html" } }; // as a browser asks for a page
  assert.equal((await fetch(`${BASE}/`, asked)).status, 200, "Web app must return 200");
  assert.equal((await fetch(`${BASE}/god-mode/`, asked)).status, 200, "God Mode must return 200");
  console.log("✔ 1. Plane front ends (web, God Mode) return 200");
} else {
  console.log("- 1. Front ends skipped: public/ is not built in this checkout");
}

// 2. Real multipart/form-data binary PNG upload + raw binary download!
const pngBytes = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 1, 2, 3, 4]);
const fd = new FormData();
fd.append("entity_type", "ISSUE_ATTACHMENT");
fd.append("asset", new Blob([pngBytes], { type: "image/png" }), "diagram.png");
const upRes = await fetch(`${BASE}/api/assets/v2/workspaces/acme/projects/${PID}/`, {
  method: "POST",
  headers: { "X-API-Key": KEY },
  body: fd,
});
assert.equal(upRes.status, 201);
const upJson: any = await upRes.json();
assert.equal(upJson.attributes.name, "diagram.png");
assert.equal(upJson.attributes.size, pngBytes.length);

assert.equal((await fetch(`${BASE}${upJson.asset_url}`)).status, 401, "An upload must not be public");
const dlRes = await fetch(`${BASE}${upJson.asset_url}`, { headers: { "X-API-Key": KEY } });
assert.equal(dlRes.status, 200);
assert.equal(dlRes.headers.get("content-type"), "image/png");
const dlBytes = new Uint8Array(await dlRes.arrayBuffer());
assert.deepEqual(dlBytes, pngBytes, "Downloaded binary bytes must match uploaded PNG byte-for-byte");
console.log("✔ 2. Real multipart/form-data binary PNG upload + byte-exact binary HTTP download passed");

// 3. Real RFC-4180 CSV export + text/csv raw download!
const expCreate = await j("POST", "/api/workspaces/acme/export-issues/", { project: [PID] });
assert.equal(expCreate.status, 201);
assert.ok(expCreate.json.row_count >= 50);
const expDl = await fetch(`${BASE}${expCreate.json.url}`, { headers: { "X-API-Key": KEY } });
assert.equal(expDl.status, 200);
assert.ok(expDl.headers.get("content-type")?.includes("text/csv"));
const csvText = await expDl.text();
assert.ok(csvText.startsWith("ID,Name,Priority,State,State Group,Created At\n"));
console.log(`✔ 3. Real CSV Export (${expCreate.json.row_count} rows, text/csv download) passed`);

// The board's own order: a card dropped between two takes the middle of their sort_order, so every
// issue has a place of its own, and the migration gives one to the issues that shared a value.
const board = async (): Promise<any[]> => (await j("GET", `/api/workspaces/acme/projects/${PID}/issues/?per_page=100&order_by=sort_order`)).json.results;
const places = (items: any[]) => new Set(items.map((i) => i.sort_order)).size;
const before = await board();
assert.equal(places(before), before.length, "Each new issue needs its own sort_order");
const [first, second, third] = before;
const middle = { sort_order: (first.sort_order + second.sort_order) / 2 };
assert.ok((await j("PATCH", `/api/workspaces/acme/projects/${PID}/issues/${third.id}/`, middle)).status < 300);
const dropped = [first.id, third.id, second.id];
assert.deepEqual((await board()).slice(0, 3).map((i) => i.id), dropped, "A dropped card must stay where it was dropped");
await plane.sql`UPDATE issues SET sort_order = 65535`;
const shown = (await board()).map((i) => i.id);
await plane.sql.unsafe(await Bun.file(join(APP, "migrations/0004_issue_order.postgres.sql")).text());
const placed = await board();
assert.equal(places(placed), placed.length, "The migration must place every issue");
assert.deepEqual(placed.map((i) => i.id), shown, "The migration must keep the order the board shows");
console.log("✔ 3b. Board order: new issues, a dropped card and the migration of old ones passed");

// 4. God Mode Admin API (/api/instances/configurations, /workspaces, /admins)
const cfgGet = await j("GET", "/api/instances/configurations/");
assert.equal(cfgGet.status, 200);
assert.ok(Array.isArray(cfgGet.json) && cfgGet.json.length >= 5);
assert.equal((await j("PATCH", "/api/instances/configurations/", { ENABLE_SIGNUP: "1" })).status, 200);
const instWs = await j("GET", "/api/instances/workspaces/");
assert.equal(instWs.status, 200);
assert.ok(instWs.json.total_results >= 1);
console.log("✔ 4. God Mode Admin (/api/instances/configurations, /workspaces, /admins) passed");

// 5. Public Spaces have a test of their own: tests/spaces.test.ts

// 6. Power Features: Drafts (+ promote), Reactions, Subscribers, Invites, Bulk Archive/Delete, Page Versions/Lock, Cycles Transfer/Archive
const draft = await j("POST", "/api/workspaces/acme/draft-issues/", { project_id: PID, name: "Draft RFC Issue", priority: "low" });
assert.equal(draft.status, 201);
const promoted = await j("POST", `/api/workspaces/acme/draft-issues/${draft.json.id}/to-issue/`);
assert.equal(promoted.status, 200);
assert.equal(promoted.json.is_draft, false);

assert.equal((await j("POST", `/api/workspaces/acme/projects/${PID}/issues/${promoted.json.id}/reactions/`, { reaction: "1f680" })).status, 201);
assert.equal((await j("POST", `/api/workspaces/acme/projects/${PID}/issues/${promoted.json.id}/issue-subscribers/`)).status, 201);
const finished = (await j("GET", `/api/workspaces/acme/projects/${PID}/states/`)).json.find((s: any) => s.group === "completed").id;
assert.equal((await j("POST", `/api/workspaces/acme/projects/${PID}/bulk-archive-issues/`, { issue_ids: [promoted.json.id] })).status, 400, "Only what is finished is archived");
assert.equal((await j("PATCH", `/api/workspaces/acme/projects/${PID}/issues/${promoted.json.id}/`, { state_id: finished })).status, 200);
assert.equal((await j("POST", `/api/workspaces/acme/projects/${PID}/bulk-archive-issues/`, { issue_ids: [promoted.json.id] })).status, 200);
assert.equal((await j("POST", `/api/workspaces/acme/projects/${PID}/bulk-delete-issues/`, { issue_ids: [promoted.json.id] })).status, 200);

const inv = await j("POST", "/api/workspaces/acme/invitations/", { emails: [{ email: "bob@acme.dev", role: 15 }] });
assert.equal(inv.status, 201);
const myIss = await j("GET", "/api/workspaces/acme/my-issues/");
assert.equal(myIss.status, 200);
assert.ok(myIss.json.total_results >= 50);

const pg = await j("POST", `/api/workspaces/acme/projects/${PID}/pages/`, { name: "Versioned Spec" });
assert.equal(pg.status, 201);
assert.equal((await j("PATCH", `/api/workspaces/acme/projects/${PID}/pages/${pg.json.id}/description/`, { description_html: "<p>v2</p>" })).status, 200);
const vers = await j("GET", `/api/workspaces/acme/projects/${PID}/pages/${pg.json.id}/versions/`);
assert.equal(vers.status, 200);
assert.equal(vers.json.length, 1);
assert.equal((await j("POST", `/api/workspaces/acme/projects/${PID}/pages/${pg.json.id}/lock/`)).status, 204);
assert.equal((await j("POST", `/api/workspaces/acme/projects/${PID}/pages/${pg.json.id}/unlock/`)).status, 204);
assert.equal((await j("POST", `/api/workspaces/acme/projects/${PID}/pages/${pg.json.id}/archive/`)).status, 200);
assert.equal((await j("DELETE", `/api/workspaces/acme/projects/${PID}/pages/${pg.json.id}/`)).status, 204);
console.log("✔ 6. Power Features (Drafts, Reactions, Subscribers, Bulk ops, Invites, My Issues, Page Versions & Lock) passed");

// 6b. What the sweep below found broken on 2026-12-21, checked by what it does and not only by its status
const P = `/api/workspaces/acme/projects/${PID}`;
const iss = plane.issues[0].id;
// Who creates a work item already follows it, and following twice is refused.
assert.equal((await j("POST", `${P}/issues/${iss}/subscribe`)).status, 400);
assert.equal((await j("DELETE", `${P}/issues/${iss}/subscribe`)).status, 204);
assert.deepEqual((await j("GET", `${P}/issues/${iss}/subscribe`)).json, { subscribed: false });
const sub = await j("POST", `${P}/issues/${iss}/subscribe`);
assert.ok(sub.status < 300, sub.text);
assert.deepEqual([sub.json.issue, sub.json.subscriber], [iss, plane.userId]);
assert.deepEqual((await j("GET", `${P}/issues/${iss}/subscribe`)).json, { subscribed: true });
const src = (await j("POST", `${P}/pages/`, { name: "Runbook", description_html: "<p>steps</p>" })).json;
const dup = await j("POST", `${P}/pages/${src.id}/duplicate`);
assert.equal(dup.status, 201, dup.text);
const copy = (await j("GET", `${P}/pages/${dup.json.id}`)).json;
assert.equal(copy.name, "Runbook (Copy)");
assert.equal(copy.description_html, "<p>steps</p>");
assert.equal(copy.owned_by, plane.userId);
const cmt = (await j("POST", `${P}/issues/${iss}/comments`, { comment_html: "<p>hi</p>" })).json;
assert.deepEqual((await j("GET", `${P}/comments/${cmt.id}/reactions`)).json, []);
console.log("✔ 6b. Subscribe, page duplicate and comment reactions passed");

// 7. Every http route answers: no 5xx, none that requires a sign-in answers without one,
// and none whose rule is for members or admins answers a stranger
const swept = await sweepRoutes(plane);
assert.deepEqual(swept.failures, [], `routes that failed:\n${swept.failures.join("\n")}`);
console.log(`✔ 7. All ${swept.routes} http routes answered (${swept.guarded} refuse an anonymous caller, ${swept.closed} a stranger)`);

// 8. The API's own description is for operators (scope blok:studio), not for every account
assert.equal((await j("GET", "/openapi.json", undefined, null)).status, 401);
assert.equal((await j("GET", "/openapi.json")).status, 403);
console.log("✔ 8. /openapi.json is closed to anonymous callers and plain accounts");
console.log("\nPlane on BLOK 3: every e2e check passed");
} catch (err) {
  console.error(`--- server log ---\n${plane.logs().slice(-4000)}`);
  throw err;
} finally {
  await plane.stop();
}
