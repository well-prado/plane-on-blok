// What the web app's menus do to work items beyond editing them: bring back and delete many,
// adopt children, change links and comments, follow, keep what a description said, and the nightly tidy.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/work_item_actions.test.ts
import assert from "node:assert/strict";
import { startPlane } from "./plane-server.ts";

const plane = await startPlane({ issues: 4 });
const { call, slug, projectId, issues, sql, userId } = plane;
const W = `/api/workspaces/${slug}`;
const P = `${W}/projects/${projectId}`;
const [first, second, third, fourth] = issues.map((i) => i.id);
const answer = async (status: number, method: string, path: string, body?: unknown, as?: string) => {
  const r = await call(method, path, body, as);
  assert.equal(r.status, status, `${method} ${path}: ${r.status} ${r.text}`);
  return r.json;
};
const join = async (name: string, role: number) => {
  const id = crypto.randomUUID();
  await sql`INSERT INTO users (id, email, username, display_name, password_hash) VALUES (${id}, ${`${name}@acme.dev`}, ${name}, ${name}, 'x')`;
  await sql`INSERT INTO workspace_members (id, workspace_id, user_id, role) SELECT gen_random_uuid(), id, ${id}, ${role} FROM workspaces WHERE slug = ${slug}`;
  await sql`INSERT INTO project_members (id, workspace_id, project_id, user_id, role) SELECT gen_random_uuid(), workspace_id, id, ${id}, ${role} FROM projects WHERE id = ${projectId}`;
  return { id, token: plane.sign({ sub: id, exp: Math.floor(Date.now() / 1000) + 600 }) };
};

try {
  const bob = await join("bob", 15);
  const gil = await join("gil", 5);
  const states = await answer(200, "GET", `${P}/states`);
  const inGroup = (group: string) => states.find((s: any) => s.group === group).id;

  // Archived, brought back, and deleted in one go.
  await answer(200, "PATCH", `${P}/issues/${fourth}`, { state_id: inGroup("completed") });
  await answer(200, "POST", `${P}/issues/${fourth}/archive`);
  await answer(403, "DELETE", `${P}/issues/${fourth}/archive`, undefined, gil.token);
  await answer(204, "DELETE", `${P}/issues/${fourth}/archive`);
  assert.equal((await answer(200, "GET", `${P}/issues/${fourth}`)).archived_at, null);

  // Children move under a new parent; a parent never becomes a child of its own.
  const adopted = await answer(200, "POST", `${P}/issues/${first}/sub-issues`, { sub_issue_ids: [second, third] });
  assert.ok(JSON.stringify(adopted).includes(second));
  assert.deepEqual((await answer(200, "GET", `${P}/issues/${first}/sub-issues`)).sub_issues.map((i: any) => i.id).sort(), [second, third].sort());
  await call("POST", `${P}/issues/${second}/sub-issues`, { sub_issue_ids: [first, second] });
  assert.equal((await answer(200, "GET", `${P}/issues/${first}`)).parent_id, null, "a circle would hide them both");

  // A comment is its author's: nobody else edits it, an admin may delete it.
  const comments = `${P}/issues/${first}/comments`;
  const his = await answer(201, "POST", comments, { comment_html: "<p>one</p>" }, bob.token);
  assert.equal(his.actor, bob.id);
  const edit = await call("PATCH", `${comments}/${his.id}`, { comment_html: "<p>mine now</p>" }, gil.token);
  assert.ok([403, 404].includes(edit.status), `${edit.status} ${edit.text}`);
  const edited = await answer(200, "PATCH", `${comments}/${his.id}`, { comment_html: "<p>two</p>" }, bob.token);
  assert.equal(edited.comment_stripped, "two");
  assert.ok(edited.edited_at);
  const removed = await call("DELETE", `${comments}/${his.id}`, undefined, gil.token);
  assert.ok([403, 404].includes(removed.status), `${removed.status} ${removed.text}`);
  await answer(204, "DELETE", `${comments}/${his.id}`);
  assert.deepEqual(await answer(200, "GET", comments), []);

  // A link changes its title and address, and refuses one that is not a web address.
  const link = await answer(201, "POST", `${P}/issues/${first}/issue-links`, { url: "https://example.com" });
  const L = `${P}/issues/${first}/issue-links/${link.id}`;
  assert.deepEqual([(await answer(200, "PATCH", L, { title: "Docs" })).title, (await answer(200, "GET", L)).url], ["Docs", "https://example.com"]);
  await answer(422, "PATCH", L, { url: "javascript:alert(1)" });
  assert.equal((await answer(200, "PATCH", L, { url: "example.org/a" })).url, "http://example.org/a");

  // Who is given a work item, or named in it, follows it.
  await answer(200, "PATCH", `${P}/issues/${second}`, { assignee_ids: [bob.id] });
  assert.deepEqual(await answer(200, "GET", `${P}/issues/${second}/subscribe`, undefined, bob.token), { subscribed: true });

  // What a description said stays readable.
  await answer(200, "PATCH", `${P}/issues/${third}`, { description_html: "<p>v1</p>" });
  await answer(200, "PATCH", `${P}/issues/${third}`, { description_html: "<p>v2</p>" }, bob.token);
  const { results } = await answer(200, "GET", `${P}/work-items/${third}/description-versions`);
  assert.ok(results.length >= 1);
  const kept = await Promise.all(results.map((v: any) => answer(200, "GET", `${P}/work-items/${third}/description-versions/${v.id}`)));
  assert.ok(kept.some((v: any) => v.description_html === "<p>v2</p>") || kept.some((v: any) => v.description_html === "<p>v1</p>"));

  // Opening it makes the editor write it again in its own form: nobody's edit.
  const trace = async () => [(await answer(200, "GET", `${P}/issues/${third}/history`)).map((l: any) => [l.id, l.created_at]), (await answer(200, "GET", `${P}/work-items/${third}/description-versions`)).results.map((v: any) => [v.id, v.last_saved_at]), (await answer(200, "GET", `${P}/issues/${third}`)).updated_at];
  const before = await trace();
  await answer(200, "PATCH", `${P}/issues/${third}`, { description_html: '<p class="editor">v2</p>', skip_activity: "true" });
  assert.deepEqual(await trace(), before);
  assert.equal((await answer(200, "GET", `${P}/issues/${third}`)).description_html, '<p class="editor">v2</p>');

  // A guest sees what they made and nothing else.
  await answer(403, "GET", `${P}/issues/${first}`, undefined, gil.token);
  assert.equal((await answer(200, "GET", `${P}/issues`, undefined, gil.token)).total_count, 0);

  // A state in use, or the default one, stays.
  await answer(400, "DELETE", `${P}/states/${states.find((s: any) => s.default).id}`);
  await answer(400, "DELETE", `${P}/states/${inGroup("completed")}`);

  // The nightly tidy: untouched work is closed, and what was done is archived, only where the project asks.
  const tidy = async () => {
    for (const name of ["archive-old", "close-old"]) await sql.unsafe(await Bun.file(new URL(`../queries/projects/${name}.sql`, import.meta.url)).text());
  };
  const of = async (id: string) => (await sql`SELECT s.state_group, i.archived_at IS NOT NULL AS archived FROM issues i JOIN states s ON s.id = i.state_id WHERE i.id = ${id}`)[0];
  await sql`UPDATE issues SET updated_at = NOW() - INTERVAL '70 days' WHERE id IN (${third}, ${fourth})`;
  await tidy();
  assert.deepEqual([(await of(third)).state_group, (await of(fourth)).archived], ["backlog", false], "no project asked for it");
  await answer(200, "PATCH", P, { close_in: 2, archive_in: "2" });
  await tidy();
  assert.deepEqual([(await of(third)).state_group, (await of(third)).archived, (await of(fourth)).archived], ["cancelled", false, true]);
  assert.equal((await of(second)).state_group, "backlog", "touched today");
  const lines = await answer(200, "GET", `${P}/issues/${third}/history`);
  assert.ok(lines.some((l: any) => l.field === "state" && l.new_value === "Cancelled"));

  await answer(200, "DELETE", `${P}/bulk-delete-issues`, { issue_ids: [second, third] });
  for (const id of [second, third]) await answer(404, "GET", `${P}/issues/${id}`);
  await answer(200, "GET", `${P}/issues/${first}`);

  // A project is archived and brought back.
  await answer(200, "POST", `${P}/archive`);
  await answer(204, "DELETE", `${P}/archive`);
  assert.equal((await answer(200, "GET", P)).archived_at, null);
  assert.ok(userId);
  console.log("ok work_item_actions");
} finally {
  await plane.stop();
}
