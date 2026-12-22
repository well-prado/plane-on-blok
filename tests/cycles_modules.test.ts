// Cycles and modules: SQL routes behind plane/access@1.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/cycles_modules.test.ts
import assert from "node:assert/strict";
import { startPlane } from "./plane-server.ts";

const plane = await startPlane({ issues: 2 });
const { call, slug, projectId, issues, sql, userId } = plane;
const W = `/api/workspaces/${slug}`;
const answer = async (status: number, method: string, path: string, body?: unknown) => {
  const r = await call(method, path, body);
  assert.equal(r.status, status, `${method} ${path}: ${r.status} ${r.text}`);
  return r.json;
};

try {
  const second = await answer(201, "POST", `${W}/projects`, { identifier: "TWO" });
  const foreign = (await answer(201, "POST", `${W}/projects/${second.id}/issues`, { name: "Elsewhere" })).id;
  for (const [kind, list] of [["cycles", "cycle-issues"], ["modules", "module-issues"]]) {
    const K = `${W}/projects/${projectId}/${kind}`;
    const made = await answer(201, "POST", K, { name: "A" });
    assert.deepEqual([made.name, made.project, made.total_issues], ["A", projectId, 0]);
    // Only work items of the same project go in, and each once.
    assert.equal((await answer(200, "POST", `${K}/${made.id}/${list}`, { issues: [...issues.map((i) => i.id), foreign] })).count, 2);
    assert.equal((await answer(200, "POST", `${K}/${made.id}/${list}`, { issue_id: issues[0].id })).count, 0);
    assert.equal((await answer(200, "GET", `${K}/${made.id}/${list}`)).total_results, 2);
    const [listed] = await answer(200, "GET", K);
    assert.deepEqual([listed.id, listed.total_issues, listed.backlog_issues, listed.completed_issues], [made.id, 2, 2, 0]);
    assert.equal((await answer(200, "PATCH", `${K}/${made.id}`, { description: "d" })).name, "A");
    await answer(404, "GET", `${W}/projects/${second.id}/${kind}/${made.id}`);
    await answer(404, "GET", `${K}/not-an-id`);
    await sql`UPDATE workspace_members SET role = 5 WHERE user_id = ${userId}`;
    await answer(200, "GET", K);
    await answer(403, "POST", K, { name: "x" });
    await sql`UPDATE workspace_members SET role = 20 WHERE user_id = ${userId}`;
    await answer(204, "DELETE", `${K}/${made.id}`);
    assert.deepEqual(await answer(200, "GET", K), []);
  }

  const C = `${W}/projects/${projectId}/cycles`;
  const status = async (start_date?: string, end_date?: string) => (await answer(201, "POST", C, { start_date, end_date })).status;
  assert.deepEqual(
    [await status(), await status("2026-01-01", "2026-01-14"), await status("2026-01-01", "2999-01-01"), await status("2999-01-01", "2999-01-14")],
    ["draft", "completed", "current", "upcoming"],
  );
  const [cycle] = await answer(200, "GET", C);
  assert.equal((await answer(200, "GET", `${C}/${cycle.id}/progress`)).total_issues, 0);
  assert.equal((await answer(200, "GET", `${C}/${cycle.id}/analytics`)).extras.total_issues, 0);
  await answer(422, "POST", `${W}/projects/${projectId}/modules`, { status: "bogus" });
  console.log("cycles and modules: ok");
} finally {
  await plane.stop();
}
