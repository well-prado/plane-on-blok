// Projects, their states, labels, estimates and each member's view: SQL routes behind plane/access@1
//.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/projects.test.ts
import assert from "node:assert/strict";
import { startPlane } from "./plane-server.ts";

const plane = await startPlane({ issues: 1 });
const { call, slug, userId, sql } = plane;
const W = `/api/workspaces/${slug}`;
const answer = async (status: number, method: string, path: string, body?: unknown) => {
  const r = await call(method, path, body);
  assert.equal(r.status, status, `${method} ${path}: ${r.status} ${r.text}`);
  return r.json;
};

try {
  const made = await answer(201, "POST", `${W}/projects`, { identifier: " two ", name: "Two", network: 0 });
  assert.deepEqual([made.identifier, made.member_role, made.network, made.project_lead], ["TWO", 20, 0, userId]);
  assert.match(made.created_at, /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z$/);
  assert.equal((await answer(409, "POST", `${W}/projects`, { identifier: "TWO" })).error, "identifier_exists");
  await answer(422, "POST", `${W}/projects`, { identifier: "a b" });
  assert.equal((await answer(200, "GET", `${W}/projects`)).length, 2, "A refused project must not be kept");
  assert.deepEqual(await answer(200, "GET", `${W}/project-identifiers?name=two`), { exists: true, identifiers: ["TWO"] });

  const P = `${W}/projects/${made.id}`;
  const states = await answer(200, "GET", `${P}/states`);
  assert.deepEqual(states.map((s: any) => s.group), ["backlog", "unstarted", "started", "completed", "cancelled"]);
  // As the official API: the default is marked on the state, and `default_state` is null until somebody sets it.
  assert.deepEqual([states.filter((s: any) => s.default).length, made.default_state], [1, null]);
  assert.equal((await answer(200, "GET", `${P}/intake-state`)).group, "triage");
  const qa = await answer(200, "POST", `${P}/states`, { name: "QA", group: "started", sequence: 36000 });
  // Plane's web app tells a taken name by the 400.
  const todo = states.find((s: any) => s.group === "unstarted");
  assert.equal((await answer(400, "POST", `${P}/states`, { name: "QA" })).message, "The state name is already taken");
  assert.equal((await answer(400, "PATCH", `${P}/states/${qa.id}`, { name: todo.name })).message, "The state name is already taken");
  assert.equal((await answer(200, "PATCH", `${P}/states/${qa.id}`, { name: "QA" })).name, "QA");
  assert.equal((await answer(200, "PATCH", `${P}/states/${qa.id}`, { color: "#111" })).name, "QA");
  await answer(404, "PATCH", `${W}/projects/${plane.projectId}/states/${qa.id}`, { name: "x" });
  await answer(204, "DELETE", `${P}/states/${qa.id}`);

  const bug = await answer(201, "POST", `${P}/issue-labels`, { name: "bug" });
  await answer(201, "POST", `${P}/issue-labels`, { name: "ui", parent: bug.id });
  await answer(200, "PATCH", `${P}/issue-labels/${bug.id}`, { name: "defect" });
  assert.deepEqual((await answer(200, "GET", `${P}/issue-labels`)).map((l: any) => l.name), ["defect", "ui"]);
  await answer(201, "POST", `${P}/project-estimates`, { name: "Sizes", type: "categories", points: [{ key: 1, value: "S" }] });
  assert.deepEqual((await answer(200, "GET", `${P}/project-estimates`))[0].points.map((p: any) => [p.key, p.value]), [[1, "S"]]);

  // A member's view keeps what an edit does not name; opening a project makes a member of whoever may see it.
  await sql`DELETE FROM project_members WHERE project_id = ${made.id}`;
  assert.equal((await answer(200, "GET", `${P}/user-properties`)).display_filters.layout, "list");
  await answer(200, "PATCH", `${P}/user-properties`, { display_filters: { layout: "kanban" } });
  const view = await answer(200, "PATCH", `${P}/user-properties`, { filters: { priority: ["high"] } });
  assert.deepEqual([view.display_filters.layout, view.display_filters.group_by, view.filters.priority], ["kanban", null, ["high"]]);
  assert.equal((await answer(200, "GET", `${P}/project-members/me`)).member.id, userId);
  assert.equal((await answer(200, "GET", P)).members.length, 1);

  assert.equal((await answer(200, "PATCH", P, { name: "Dois", cycle_view: false })).cycle_view, false);
  assert.equal((await answer(200, "PATCH", P, {})).name, "Dois");
  await sql`UPDATE workspace_members SET role = 5 WHERE user_id = ${userId}`;
  await answer(200, "GET", P);
  await answer(403, "PATCH", P, { name: "x" });
  await answer(403, "DELETE", P);
  await sql`UPDATE workspace_members SET role = 20 WHERE user_id = ${userId}`;
  await answer(204, "DELETE", P);
  await answer(404, "GET", P);
  await answer(404, "GET", `${W}/projects/not-an-id`);
  console.log("projects: ok");
} finally {
  await plane.stop();
}
