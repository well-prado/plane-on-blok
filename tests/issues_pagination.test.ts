// The work item lists page by Plane's cursor, whole or per column of a board, with real totals.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun test tests/issues_pagination.test.ts
import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { type Plane, startPlane } from "./plane-server.ts";

const BACKLOG_COUNT = 135;
const IN_PROGRESS_COUNT = 70;
const DONE_COUNT = 50;
const ACTIVE_TOTAL = BACKLOG_COUNT + IN_PROGRESS_COUNT + DONE_COUNT;
const ARCHIVED_TOTAL = 215;

let plane: Plane;
let STATE_BACKLOG: string;
let STATE_IN_PROGRESS: string;
let STATE_DONE: string;

beforeAll(async () => {
  plane = await startPlane({ issues: 0 });
  const { sql, projectId } = plane;
  const [project] = await sql`SELECT workspace_id FROM projects WHERE id = ${projectId}`;
  const states = await sql`SELECT id, state_group FROM states WHERE project_id = ${projectId}`;
  const state = (group: string): string => states.find((s: any) => s.state_group === group).id;
  [STATE_BACKLOG, STATE_IN_PROGRESS, STATE_DONE] = [state("backlog"), state("started"), state("completed")];

  // Priorities cycle, 51 of each among the active ones; the archived ones were all updated at once,
  // so only the number tells them apart. A draft and one in triage are in no list.
  let from = 1;
  const add = async (count: number, stateId: string, archived: string | null, draft = false) => {
    await sql`
      INSERT INTO issues (id, project_id, workspace_id, sequence_id, name, priority, state_id, archived_at, updated_at, is_draft)
      SELECT gen_random_uuid(), ${projectId}, ${project.workspace_id}, n, 'Issue ' || n, (ARRAY['urgent', 'high', 'medium', 'low', 'none'])[(n - 1) % 5 + 1],
        ${stateId}, ${archived}::timestamptz, COALESCE(${archived}::timestamptz, NOW()), ${draft}
      FROM generate_series(${from}::int, ${from + count - 1}::int) n`;
    from += count;
  };
  await add(BACKLOG_COUNT, STATE_BACKLOG, null);
  await add(IN_PROGRESS_COUNT, STATE_IN_PROGRESS, null);
  await add(DONE_COUNT, STATE_DONE, null);
  await add(1, STATE_BACKLOG, null, true);
  await add(1, state("triage"), null);
  await add(120, STATE_BACKLOG, "2026-01-15T12:00:00Z");
  await add(ARCHIVED_TOTAL - 120, STATE_DONE, "2026-01-15T12:00:00Z");
});

afterAll(() => plane?.stop());

async function callIssues(action: "list" | "archived-list", query: Record<string, unknown> = {}) {
  const asked = new URLSearchParams(Object.entries(query).map(([k, v]) => [k, String(v)]));
  const path = action === "list" ? "issues" : "archived-issues";
  const res = await plane.call("GET", `/api/workspaces/${plane.slug}/projects/${plane.projectId}/${path}/?${asked}`);
  expect(res.status).toBe(200);
  return res.json;
}

describe("Plane issues pagination (>200 issues)", () => {
  test("list paginates all 255 active issues with Plane cursor and reports real totals", async () => {
    const p0 = await callIssues("list");
    expect(p0.results).toHaveLength(100);
    expect(p0.count).toBe(100);
    expect(p0.total_count).toBe(ACTIVE_TOTAL);
    expect(p0.total_results).toBe(ACTIVE_TOTAL);
    expect(p0.total_pages).toBe(3);
    expect(p0.next_page_results).toBe(true);
    expect(p0.prev_page_results).toBe(false);
    expect(p0.next_cursor).toBe("100:1:0");
    expect(p0.prev_cursor).toBe("100:-1:1");

    const p1 = await callIssues("list", { cursor: p0.next_cursor });
    expect(p1.results).toHaveLength(100);
    expect(p1.count).toBe(100);
    expect(p1.total_count).toBe(ACTIVE_TOTAL);
    expect(p1.total_results).toBe(ACTIVE_TOTAL);
    expect(p1.next_page_results).toBe(true);
    expect(p1.prev_page_results).toBe(true);
    expect(p1.next_cursor).toBe("100:2:0");
    expect(p1.prev_cursor).toBe("100:0:1");

    const p2 = await callIssues("list", { cursor: p1.next_cursor });
    expect(p2.results).toHaveLength(55);
    expect(p2.count).toBe(55);
    expect(p2.total_count).toBe(ACTIVE_TOTAL);
    expect(p2.total_results).toBe(ACTIVE_TOTAL);
    expect(p2.next_page_results).toBe(false);
    expect(p2.prev_page_results).toBe(true);
    expect(p2.prev_cursor).toBe("100:1:1");

    // Union of all 3 pages equals all 255 active issues with no duplicates or gaps.
    const allIds = new Set([...p0.results, ...p1.results, ...p2.results].map((x: any) => x.id));
    expect(allIds.size).toBe(ACTIVE_TOTAL);

    // Navigating backwards with prev_cursor returns exact page 0 items.
    const backToP0 = await callIssues("list", { cursor: p1.prev_cursor });
    expect(backToP0.prev_page_results).toBe(false);
    expect(backToP0.next_page_results).toBe(true);
    expect(backToP0.results.map((x: any) => x.id)).toEqual(p0.results.map((x: any) => x.id));
  });

  test("list respects per_page cap (200), cursor per_page, out-of-range and invalid cursors", async () => {
    const capped = await callIssues("list", { per_page: "1000" });
    expect(capped.results).toHaveLength(200);
    expect(capped.total_count).toBe(ACTIVE_TOTAL);
    expect(capped.next_page_results).toBe(true);
    expect(capped.next_cursor).toBe("200:1:0");

    const rest = await callIssues("list", { cursor: capped.next_cursor });
    expect(rest.results).toHaveLength(55);
    expect(rest.next_page_results).toBe(false);
    expect(rest.prev_page_results).toBe(true);

    // Cursor carrying its own per_page without query per_page
    const custom = await callIssues("list", { cursor: "50:4:0" });
    expect(custom.results).toHaveLength(50);
    expect(custom.next_page_results).toBe(true);
    expect(custom.next_cursor).toBe("50:5:0");
    const customLast = await callIssues("list", { cursor: custom.next_cursor });
    expect(customLast.results).toHaveLength(5);
    expect(customLast.next_page_results).toBe(false);

    // Past the end
    const past = await callIssues("list", { cursor: "100:9:0" });
    expect(past.results).toHaveLength(0);
    expect(past.count).toBe(0);
    expect(past.total_count).toBe(ACTIVE_TOTAL);
    expect(past.next_page_results).toBe(false);
    expect(past.prev_page_results).toBe(true);

    // Negative page / bogus cursor fall back safely to page 0
    const neg = await callIssues("list", { cursor: "100:-1:1" });
    expect(neg.results).toHaveLength(100);
    expect(neg.prev_page_results).toBe(false);
    const bogus = await callIssues("list", { cursor: "not-a-cursor" });
    expect(bogus.results).toHaveLength(100);
    expect(bogus.prev_page_results).toBe(false);
  });

  test("list applies filters before pagination so total_count and pages match filtered subset", async () => {
    // 255 / 5 priorities = 51 urgent issues spread across the whole project.
    const collected: string[] = [];
    let cursor: string | undefined;
    let pages = 0;
    while (true) {
      const res = await callIssues("list", { priority: "urgent", per_page: 20, ...(cursor ? { cursor } : {}) });
      expect(res.total_count).toBe(51);
      expect(res.total_results).toBe(51);
      expect(res.total_pages).toBe(3);
      for (const it of res.results) {
        expect(it.priority).toBe("urgent");
        collected.push(it.id);
      }
      pages++;
      if (!res.next_page_results) break;
      cursor = res.next_cursor;
    }
    expect(pages).toBe(3);
    expect(new Set(collected).size).toBe(51);

    const doneOnly = await callIssues("list", { state_group: "completed", per_page: 20 });
    expect(doneOnly.total_count).toBe(DONE_COUNT);
    expect(doneOnly.results).toHaveLength(20);
    expect(doneOnly.next_page_results).toBe(true);
  });

  test("archived-list paginates all 215 archived issues deterministically", async () => {
    const seen = new Set<string>();
    let cursor: string | undefined;
    let pages = 0;
    while (true) {
      const res = await callIssues("archived-list", cursor ? { cursor } : {});
      expect(res.total_count).toBe(ARCHIVED_TOTAL);
      expect(res.total_results).toBe(ARCHIVED_TOTAL);
      expect(res.total_pages).toBe(3);
      for (const it of res.results) {
        expect(it.archived_at).not.toBeNull();
        seen.add(it.id);
      }
      pages++;
      if (!res.next_page_results) break;
      expect(res.next_cursor).toBe(`100:${pages}:0`);
      cursor = res.next_cursor;
    }
    expect(pages).toBe(3);
    expect(seen.size).toBe(ARCHIVED_TOTAL);
  });

  test("grouped (kanban) mode reports real totals per group and root, and paginates with cursor & group_id", async () => {
    const p0 = await callIssues("list", { group_by: "state_id" });
    expect(p0.grouped_by).toBe("state_id");
    expect(p0.total_count).toBe(ACTIVE_TOTAL);
    expect(p0.total_results).toBe(ACTIVE_TOTAL);
    expect(p0.next_page_results).toBe(true);
    expect(p0.prev_page_results).toBe(false);
    expect(p0.next_cursor).toBe("100:1:0");
    expect(p0.total_pages).toBe(2);

    // Backlog has 135 (> 100), In Progress 70, Done 50
    expect(p0.results[STATE_BACKLOG].results).toHaveLength(100);
    expect(p0.results[STATE_BACKLOG].total_results).toBe(BACKLOG_COUNT);
    expect(p0.results[STATE_BACKLOG].next_page_results).toBe(true);
    expect(p0.results[STATE_BACKLOG].next_cursor).toBe("100:1:0");

    expect(p0.results[STATE_IN_PROGRESS].results).toHaveLength(IN_PROGRESS_COUNT);
    expect(p0.results[STATE_IN_PROGRESS].total_results).toBe(IN_PROGRESS_COUNT);
    expect(p0.results[STATE_IN_PROGRESS].next_page_results).toBe(false);

    expect(p0.results[STATE_DONE].results).toHaveLength(DONE_COUNT);
    expect(p0.results[STATE_DONE].total_results).toBe(DONE_COUNT);
    expect(p0.results[STATE_DONE].next_page_results).toBe(false);

    // Next page gets remaining 35 from Backlog
    const p1 = await callIssues("list", { group_by: "state_id", cursor: p0.next_cursor });
    expect(p1.total_count).toBe(ACTIVE_TOTAL);
    expect(p1.total_results).toBe(ACTIVE_TOTAL);
    expect(p1.next_page_results).toBe(false);
    expect(p1.prev_page_results).toBe(true);
    expect(p1.results[STATE_BACKLOG].results).toHaveLength(35);
    expect(p1.results[STATE_BACKLOG].total_results).toBe(BACKLOG_COUNT);
    expect(p1.results[STATE_BACKLOG].next_page_results).toBe(false);
    expect(p1.results[STATE_BACKLOG].prev_page_results).toBe(true);

    const groupedIds = new Set<string>();
    for (const page of [p0, p1]) {
      for (const g of Object.values(page.results) as any[]) {
        for (const it of g.results) groupedIds.add(it.id);
      }
    }
    expect(groupedIds.size).toBe(ACTIVE_TOTAL);

    // Column-level load more with group_id
    const colNext = await callIssues("list", {
      group_by: "state_id",
      group_id: STATE_BACKLOG,
      cursor: p0.results[STATE_BACKLOG].next_cursor,
    });
    expect(Object.keys(colNext.results)).toEqual([STATE_BACKLOG]);
    expect(colNext.results[STATE_BACKLOG].results).toHaveLength(35);
    expect(colNext.results[STATE_BACKLOG].total_results).toBe(BACKLOG_COUNT);
    expect(colNext.results[STATE_BACKLOG].next_page_results).toBe(false);
    expect(colNext.results[STATE_BACKLOG].prev_page_results).toBe(true);

    // layout=kanban with smaller per_page paginates every column
    const kanbanIds = new Set<string>();
    let kCursor: string | undefined;
    let kPages = 0;
    while (true) {
      const k = await callIssues("list", { layout: "kanban", per_page: 30, ...(kCursor ? { cursor: kCursor } : {}) });
      expect(k.total_count).toBe(ACTIVE_TOTAL);
      for (const g of Object.values(k.results) as any[]) {
        for (const it of g.results) kanbanIds.add(it.id);
      }
      kPages++;
      if (!k.next_page_results) break;
      kCursor = k.next_cursor;
    }
    expect(kPages).toBe(5); // ceil(135 / 30) = 5
    expect(kanbanIds.size).toBe(ACTIVE_TOTAL);

    // group_by=priority
    const prio0 = await callIssues("list", { group_by: "priority", per_page: 40 });
    expect(prio0.total_count).toBe(ACTIVE_TOTAL);
    expect(prio0.next_page_results).toBe(true);
    expect(prio0.results.urgent.total_results).toBe(51);
    expect(prio0.results.urgent.results).toHaveLength(40);
    expect(prio0.results.urgent.next_page_results).toBe(true);
    const prio1 = await callIssues("list", { group_by: "priority", cursor: prio0.next_cursor });
    expect(prio1.results.urgent.results).toHaveLength(11);
    expect(prio1.next_page_results).toBe(false);

    // archived-list grouped
    const archGrp0 = await callIssues("archived-list", { group_by: "state_id" });
    expect(archGrp0.total_count).toBe(ARCHIVED_TOTAL);
    expect(archGrp0.next_page_results).toBe(true);
    expect(archGrp0.results[STATE_BACKLOG].total_results).toBe(120);
    expect(archGrp0.results[STATE_BACKLOG].results).toHaveLength(100);
    const archGrp1 = await callIssues("archived-list", { group_by: "state_id", cursor: archGrp0.next_cursor });
    expect(archGrp1.results[STATE_BACKLOG].results).toHaveLength(20);
    expect(archGrp1.next_page_results).toBe(false);
  });
});
