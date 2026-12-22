// Cycles, modules, estimates, views and favorites as the web app uses them.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/planning.test.ts
import assert from "node:assert/strict";
import { hashPassword } from "../lib/session/session.ts";
import { startPlane } from "./plane-server.ts";

const plane = await startPlane({ issues: 3 });
const { call, slug, projectId, issues, sql, userId } = plane;
const W = `/api/workspaces/${slug}`;
const P = `${W}/projects/${projectId}`;
const [first, second, third] = issues.map((i) => i.id);
const nobody = crypto.randomUUID();
const answer = async (status: number, method: string, path: string, body?: unknown, as?: string) => {
  const r = await call(method, path, body, as);
  assert.equal(r.status, status, `${method} ${path}: ${r.status} ${r.text}`);
  return r.json;
};
const day = (n: number) => new Date(Date.now() + n * 86_400_000).toISOString().slice(0, 10);

try {
  const bobId = crypto.randomUUID();
  await sql`INSERT INTO users (id, email, username, password_hash) VALUES (${bobId}, 'bob@acme.dev', 'bob', ${hashPassword("bob-password")})`;
  const bob = (await answer(200, "POST", "/auth/sign-in", { email: "bob@acme.dev", password: "bob-password" })).access_token;
  await sql`INSERT INTO workspace_members (id, workspace_id, user_id, role) SELECT gen_random_uuid(), id, ${bobId}, 15 FROM workspaces WHERE slug = ${slug}`;
  await sql`INSERT INTO project_members (id, workspace_id, project_id, user_id, role) SELECT gen_random_uuid(), workspace_id, id, ${bobId}, 15 FROM projects WHERE id = ${projectId}`;
  const done = (await answer(200, "GET", `${P}/states`)).find((s: any) => s.group === "completed").id;

  // Cycles: both dates or none, in order; a work item is in one cycle at a time.
  const C = `${P}/cycles`;
  await answer(400, "POST", C, { name: "Half", start_date: day(0) });
  await answer(400, "POST", C, { name: "Backwards", start_date: day(5), end_date: day(1) });
  const now = (await answer(201, "POST", C, { name: "Now", start_date: day(-2), end_date: day(5) })).id;
  const next = (await answer(201, "POST", C, { name: "Next" })).id;
  assert.equal((await answer(200, "POST", `${C}/date-check`, { start_date: day(0), end_date: day(1) })).status, false);
  assert.equal((await answer(200, "POST", `${C}/date-check`, { start_date: day(0), end_date: day(1), cycle_id: now })).status, true);
  await answer(201, "POST", `${C}/${next}/cycle-issues`, { issues: [first] });
  await answer(201, "POST", `${C}/${now}/cycle-issues`, { issues: [first, second, third] });
  assert.equal((await answer(200, "GET", `${C}/${next}`)).total_issues, 0);
  const moves = await sql`SELECT verb, old_value, new_value FROM issue_activities WHERE issue_id = ${first} AND field = 'cycles' ORDER BY created_at`;
  assert.deepEqual(moves.map((m: any) => [m.verb, m.old_value, m.new_value]), [["created", null, "Next"], ["updated", "Next", "Now"]]);
  await answer(204, "DELETE", `${C}/${now}/cycle-issues/${third}`);
  assert.deepEqual((await answer(200, "GET", `${C}?cycle_view=current`)).map((c: any) => [c.id, c.total_issues]), [[now, 2]]);
  const seen = await answer(200, "GET", `${C}/${now}/cycle-issues?group_by=priority&order_by=sort_order`);
  assert.deepEqual([seen.grouped_by, seen.total_results], ["priority", 2]);
  assert.equal((await answer(200, "PATCH", `${C}/${next}`, { start_date: day(6), end_date: day(9) })).status, "UPCOMING");
  assert.deepEqual([(await answer(200, "PATCH", `${C}/${next}`, { start_date: null, end_date: null })).status], ["DRAFT"]);
  assert.equal((await answer(201, "PATCH", `${C}/${now}/user-properties`, { display_filters: { layout: "kanban" } })).display_filters.layout, "kanban");
  assert.equal((await answer(200, "GET", `${C}/${now}/user-properties`)).display_filters.layout, "kanban");
  assert.equal((await answer(200, "GET", `${C}/${now}/user-properties`, undefined, bob)).display_filters.layout, "list");

  // What a cycle left open moves on, and the cycle keeps the numbers it had.
  await answer(200, "PATCH", `${P}/issues/${first}`, { state_id: done });
  await answer(400, "POST", `${C}/${now}/archive`);
  await sql`UPDATE cycles SET start_date = ${day(-9)}, end_date = ${day(-1)} WHERE id = ${now}`;
  assert.equal((await answer(200, "POST", `${C}/${now}/transfer-issues`, { new_cycle_id: next })).transferred, 1);
  const kept = await answer(200, "GET", `${C}/${now}/progress`);
  assert.deepEqual([kept.total_issues, kept.completed_issues], [2, 1]);
  await answer(400, "POST", `${C}/${next}/transfer-issues`, { new_cycle_id: now });
  await answer(400, "POST", `${C}/${now}/cycle-issues`, { issues: [third] });
  await answer(400, "PATCH", `${C}/${now}`, { name: "Renamed" });
  assert.equal((await answer(200, "PATCH", `${C}/${now}`, { sort_order: 7 })).sort_order, 7);

  // A favorite is in the list once, and goes when its cycle is archived.
  await answer(204, "POST", `${P}/user-favorite-cycles`, { cycle: now });
  await answer(204, "POST", `${P}/user-favorite-cycles`, { cycle: now });
  assert.deepEqual((await answer(200, "GET", C)).map((c: any) => [c.id, c.is_favorite]), [[now, true], [next, false]]);
  assert.equal((await answer(200, "GET", C, undefined, bob))[0].is_favorite, false);
  assert.equal((await answer(200, "GET", `${W}/user-favorites`)).length, 1);
  assert.ok((await answer(200, "POST", `${C}/${now}/archive`)).archived_at);
  assert.deepEqual(await answer(200, "GET", `${W}/user-favorites`), []);
  assert.deepEqual((await answer(200, "GET", `${P}/archived-cycles`)).map((c: any) => c.id), [now]);
  assert.equal((await answer(200, "GET", `${P}/archived-cycles/${now}`)).distribution.completion_chart[day(-9)], 1);
  await answer(204, "DELETE", `${C}/${now}/archive`);
  assert.equal((await answer(200, "GET", C)).length, 2);
  await answer(403, "DELETE", `${C}/${now}`, undefined, bob);
  await answer(204, "DELETE", `${C}/${now}`);

  // Modules: members, links, dates that can be cleared, and work items from both sides.
  const M = `${P}/modules`;
  const made = await answer(201, "POST", M, { name: "Core", lead_id: bobId, member_ids: [userId, bobId, nobody], start_date: day(0), target_date: day(3) });
  assert.deepEqual([made.lead_id, made.member_ids.toSorted()], [bobId, [userId, bobId].toSorted()]);
  await answer(400, "POST", M, { name: "Core" });
  const other = (await answer(201, "POST", M, { name: "Other" })).id;
  await answer(400, "PATCH", `${M}/${other}`, { name: "Core" });
  const cleared = await answer(200, "PATCH", `${M}/${made.id}`, { lead_id: null, member_ids: [bobId], start_date: null, target_date: null });
  assert.deepEqual([cleared.name, cleared.lead_id, cleared.member_ids, cleared.start_date, cleared.target_date], ["Core", null, [bobId], null, null]);
  await answer(201, "POST", `${M}/${made.id}/issues`, { issues: [first, second] });
  await answer(201, "POST", `${P}/issues/${first}/modules`, { modules: [other], removed_modules: [made.id] });
  assert.deepEqual((await answer(200, "GET", `${M}/${made.id}/issues`)).results.map((i: any) => i.id), [second]);
  assert.deepEqual((await answer(200, "GET", `${M}/${other}/issues`)).results.map((i: any) => i.id), [first]);
  await answer(204, "DELETE", `${M}/${other}/issues/${first}`);
  const history = await sql`SELECT verb, COALESCE(new_value, old_value) AS name FROM issue_activities WHERE issue_id = ${first} AND field = 'modules' ORDER BY created_at, verb`;
  assert.deepEqual(history.map((h: any) => `${h.verb} ${h.name}`).toSorted(), ["created Core", "created Other", "deleted Core", "deleted Other"]);
  const L = `${M}/${made.id}/module-links`;
  const link = await answer(201, "POST", L, { url: "example.com", title: "Docs" });
  assert.equal(link.url, "http://example.com");
  await answer(400, "POST", L, { url: "http://example.com" });
  await answer(400, "POST", L, { url: "" });
  assert.equal((await answer(200, "PATCH", `${L}/${link.id}`, { url: "https://example.org", title: "Site" })).title, "Site");
  assert.deepEqual((await answer(200, "GET", `${M}/${made.id}`)).link_module.map((l: any) => l.url), ["https://example.org"]);
  await answer(204, "DELETE", `${L}/${link.id}`);
  await answer(400, "POST", `${M}/${made.id}/archive`);
  await answer(200, "PATCH", `${M}/${made.id}`, { status: "completed" });
  await answer(200, "POST", `${M}/${made.id}/archive`);
  await answer(400, "PATCH", `${M}/${made.id}`, { name: "x" });
  assert.deepEqual((await answer(200, "GET", `${P}/archived-modules`)).map((m: any) => m.id), [made.id]);
  await answer(204, "DELETE", `${M}/${made.id}/archive`);
  await answer(403, "DELETE", `${M}/${made.id}`, undefined, bob);
  await answer(204, "DELETE", `${M}/${made.id}`);

  // Estimates: a point that goes gives its work items to another, and the ones after it move up.
  const E = `${P}/estimates`;
  const points = (...values: string[]) => values.map((value, i) => ({ key: i + 1, value }));
  await answer(400, "POST", E, { estimate: { name: "Bad", type: "points" }, estimate_points: points("1", "big") });
  await answer(400, "POST", E, { estimate: { name: "None", type: "points" }, estimate_points: [] });
  const scale = await answer(200, "POST", E, { estimate: { name: "Scale", type: "points", last_used: true }, estimate_points: points("1", "2", "5") });
  const [one, two] = scale.points.map((p: any) => p.id);
  await sql`UPDATE projects SET estimate_id = ${scale.id} WHERE id = ${projectId}`;
  await answer(200, "PATCH", `${P}/issues/${second}`, { estimate_point: one });
  assert.equal((await answer(200, "GET", `${C}/${next}/analytics?type=points`)).completion_chart !== undefined, true);
  const eight = await answer(200, "POST", `${E}/${scale.id}/estimate-points`, { value: "8" });
  assert.equal(eight.key, 4);
  await answer(400, "PATCH", `${E}/${scale.id}/estimate-points/${eight.id}`, { value: "many" });
  assert.equal((await answer(200, "PATCH", `${E}/${scale.id}/estimate-points/${eight.id}`, { value: "13" })).value, "13");
  const left = await answer(200, "DELETE", `${E}/${scale.id}/estimate-points/${one}`, { new_estimate_id: two });
  assert.deepEqual(left.map((p: any) => [p.key, p.value]), [[1, "2"], [2, "5"], [3, "13"]]);
  assert.equal((await answer(200, "GET", `${P}/issues/${second}`)).estimate_point, two);
  const sizes = await answer(200, "PATCH", `${E}/${scale.id}`, { estimate: { name: "Sizes", type: "categories" }, estimate_points: [{ id: two, key: 1, value: "S" }] });
  assert.deepEqual([sizes.name, sizes.type, sizes.points[0].value], ["Sizes", "categories", "S"]);
  // Back to numbers would leave a word among the points, so nothing of that edit stays.
  await answer(400, "PATCH", `${E}/${scale.id}`, { estimate: { name: "Numbers", type: "points" } });
  assert.equal((await answer(200, "GET", `${E}/${scale.id}`)).name, "Sizes");
  await answer(204, "DELETE", `${E}/${scale.id}`);
  assert.equal((await answer(200, "GET", `${P}/issues/${second}`)).estimate_point, null);
  assert.equal((await sql`SELECT estimate_id FROM projects WHERE id = ${projectId}`)[0].estimate_id, null);

  // Views: a private one is its owner's, a locked one does not change, and only the owner edits.
  for (const base of [`${P}/views`, `${W}/views`]) {
    const view = await answer(201, "POST", base, { name: "Urgent", rich_filters: { priority__in: "urgent" }, access: 1 });
    assert.deepEqual([view.rich_filters, view.is_favorite], [{ priority__in: "urgent" }, false]);
    await answer(400, "PATCH", `${base}/${view.id}`, { name: "Mine now" }, bob);
    await answer(403, "DELETE", `${base}/${view.id}`, undefined, bob);
    assert.equal((await answer(200, "PATCH", `${base}/${view.id}`, { name: "Hot", access: 0 })).name, "Hot");
    await answer(404, "GET", `${base}/${view.id}`, undefined, bob);
    assert.deepEqual(await answer(200, "GET", base, undefined, bob), []);
    await sql`UPDATE issue_views SET is_locked = TRUE WHERE id = ${view.id}`;
    await answer(400, "PATCH", `${base}/${view.id}`, { name: "x" });
    await answer(204, "DELETE", `${base}/${view.id}`);
    await answer(404, "GET", `${base}/${view.id}`);
  }

  // Favorites: folders hold others, and nobody touches someone else's.
  const F = `${W}/user-favorites`;
  const folder = (await answer(200, "POST", F, { entity_type: "folder", name: "Work", is_folder: true })).id;
  await answer(404, "POST", F, { entity_type: "module", entity_identifier: nobody });
  await answer(204, "POST", `${W}/user-favorite-projects`, { project: projectId });
  const project = (await answer(200, "GET", F)).find((f: any) => f.entity_type === "project");
  assert.equal(project.entity_data.id, projectId);
  await answer(404, "PATCH", `${F}/${project.id}`, { parent: folder }, bob);
  assert.equal((await answer(200, "PATCH", `${F}/${project.id}`, { parent: folder })).parent, folder);
  assert.deepEqual((await answer(200, "GET", F)).map((f: any) => f.id), [folder]);
  assert.deepEqual((await answer(200, "GET", `${F}/${folder}/group`)).map((f: any) => f.id), [project.id]);
  assert.equal((await answer(200, "PATCH", `${F}/${folder}`, { name: "Job" })).name, "Job");
  assert.equal((await answer(200, "PATCH", `${F}/${project.id}`, { parent: null })).parent, null);
  await answer(204, "DELETE", `${W}/user-favorite-projects/${projectId}`);
  await answer(204, "DELETE", `${F}/${folder}`);
  assert.deepEqual(await answer(200, "GET", F), []);
  console.log("planning: ok");
} finally {
  await plane.stop();
}
