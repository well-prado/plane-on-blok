// A work item's life by its routes: made, edited, related, commented and deleted, with what
// each edit leaves in its history and what it may not name.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/issues.test.ts
import assert from "node:assert/strict";
import { startPlane } from "./plane-server.ts";

const plane = await startPlane({ issues: 1 });
const { call, slug, projectId, userId } = plane;
const W = `/api/workspaces/${slug}`;
const P = `${W}/projects/${projectId}`;
const answer = async (status: number, method: string, path: string, body?: unknown) => {
  const r = await call(method, path, body);
  assert.equal(r.status, status, `${method} ${path}: ${r.status} ${r.text}`);
  return r.json;
};

try {
  const states = await answer(200, "GET", `${P}/states`);
  const inGroup = (group: string) => states.find((s: any) => s.group === group).id;
  const label = (await answer(201, "POST", `${P}/issue-labels`, { name: "bug", color: "#f00" })).id;
  const other = `${W}/projects/${(await answer(201, "POST", `${W}/projects`, { identifier: "OPS", name: "Ops" })).id}`;
  const foreignState = (await answer(200, "GET", `${other}/states`))[0].id;

  // It starts in the project's default state, on top of its column, with who and what it names.
  const parent = (await answer(201, "POST", `${P}/issues`, { name: "Epic" })).id;
  const made = await answer(201, "POST", `${P}/issues`, {
    name: "Login", description_html: "<p>Sign <b>in</b></p>", priority: "high", parent_id: parent, assignee_ids: [userId, crypto.randomUUID()], label_ids: [label],
    target_date: "2027-01-10", estimate_point: "3",
  });
  assert.deepEqual([made.state_id, made.description_stripped, made.priority, made.parent_id, made.assignee_ids, made.label_ids, made.estimate_point],
    [states.find((s: any) => s.default).id, "Sign in", "high", parent, [userId], [label], "3"]);
  assert.ok(made.sort_order < (await answer(200, "GET", `${P}/issues/${parent}`)).sort_order);
  const I = `${P}/issues/${made.id}`;

  // Two made at once get numbers of their own.
  const both = await Promise.all([1, 2, 3, 4].map((n) => answer(201, "POST", `${P}/issues`, { name: `n${n}` })));
  assert.equal(new Set(both.map((i) => i.sequence_id)).size, 4);

  // An edit changes what it names and nothing else; null clears a date, the estimate and the parent.
  const started = await answer(200, "PATCH", I, { state_id: inGroup("started"), priority: "urgent" });
  assert.deepEqual([started.name, started.priority, started.target_date, started.label_ids, started.completed_at], ["Login", "urgent", "2027-01-10", [label], null]);
  const done = await answer(200, "PATCH", I, { state_id: inGroup("completed") });
  assert.ok(done.completed_at);
  assert.equal((await answer(200, "PATCH", I, { name: "Sign-in" })).completed_at, done.completed_at);
  const cleared = await answer(200, "PATCH", I, { state_id: inGroup("backlog"), target_date: null, estimate_point: null, parent_id: null, assignee_ids: [], label_ids: null });
  assert.deepEqual([cleared.completed_at, cleared.target_date, cleared.estimate_point, cleared.parent_id, cleared.assignee_ids, cleared.label_ids], [null, null, null, null, [], [label]]);

  // Its history says each change, one line per field; dragging the card says nothing.
  await answer(200, "PATCH", I, { sort_order: 5 });
  const history = (await answer(200, "GET", `${I}/history`)).map((a: any) => [a.verb, a.field, a.old_value, a.new_value]);
  // The lines the official API writes.
  assert.deepEqual(history.filter((a: any) => a[1] !== "state").map((a: any) => a.map((v: any) => v ?? "null").join(" | ")).sort(), [
    "created | null | null | null", "removed | estimate_points | 3 | null",
    "updated | assignees |  | Ada", "updated | assignees | Ada | ", "updated | name | Login | Sign-in",
    "updated | parent | CORE-2 | ", "updated | priority | high | urgent", "updated | target_date | 2027-01-10 | ",
  ]);
  assert.deepEqual(history.filter((a: any) => a[1] === "state").map((a: any) => a[3]), ["In Progress", "Done", "Backlog"]);

  // What it may not name: a state of another project, itself as parent, no such priority.
  for (const [body, status] of [[{ state_id: foreignState }, 400], [{ parent_id: made.id }, 400], [{ parent_id: "zzz" }, 400], [{ priority: "asap" }, 422]] as const) await answer(status, "PATCH", I, body);
  await answer(400, "POST", `${P}/issues`, { name: "x", state_id: foreignState });
  assert.deepEqual(await answer(200, "GET", I), { ...cleared, sort_order: 5, updated_at: (await answer(200, "GET", I)).updated_at });

  // Children, relations and links.
  await answer(200, "PATCH", I, { parent_id: parent });
  const children = await answer(200, "GET", `${P}/issues/${parent}/sub-issues`);
  assert.deepEqual([children.sub_issues.map((i: any) => i.id), children.state_distribution], [[made.id], { backlog: [made.id] }]);
  await answer(201, "POST", `${I}/issue-relation`, { relation_type: "blocked_by", issues: [parent, crypto.randomUUID()] });
  await answer(201, "POST", `${I}/issue-relation`, { relation_type: "blocked_by", issues: [parent] });
  await answer(422, "POST", `${I}/issue-relation`, { relation_type: "likes", issues: [parent] });
  const relations = await answer(200, "GET", `${I}/issue-relation`);
  assert.deepEqual([relations.blocked_by.map((i: any) => i.id), relations.blocking], [[parent], []]);
  const link = await answer(201, "POST", `${I}/issue-links`, { url: "https://example.com" });
  assert.equal(link.title, "");
  await answer(422, "POST", `${I}/issue-links`, { url: "javascript:alert(1)" });
  await answer(204, "DELETE", `${I}/issue-links/${link.id}`);
  assert.deepEqual(await answer(200, "GET", `${I}/issue-links`), []);

  // A comment, then the end: archived, then gone. An id that names nothing is 404 everywhere.
  const comment = await answer(201, "POST", `${I}/comments`, { comment_html: "<p>hi</p>" });
  assert.deepEqual([comment.comment_stripped, comment.actor_detail.id, comment.comment_reactions], ["hi", userId, []]);
  await answer(400, "POST", `${I}/archive`); // only what is finished is put away
  await answer(200, "PATCH", I, { state_id: inGroup("completed") });
  assert.ok((await answer(200, "POST", `${I}/archive`)).archived_at);
  await answer(204, "DELETE", I);
  for (const id of [made.id, "zzz"]) {
    for (const path of ["", "/history", "/comments", "/sub-issues", "/issue-links", "/issue-relation", "/issue-attachments", "/reactions", "/issue-subscribers"]) await answer(404, "GET", `${P}/issues/${id}${path}`);
    await answer(404, "PATCH", `${P}/issues/${id}`, { name: "x" });
    await answer(404, "DELETE", `${P}/issues/${id}`);
  }
  console.log("ok issues");
} finally {
  await plane.stop();
}
