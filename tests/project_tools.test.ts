// Pages, intake, reports, exports, webhooks and God Mode, answered by SQL steps: what each
// keeps, and who it is for.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/project_tools.test.ts
import assert from "node:assert/strict";
import { hashPassword } from "../lib/session/session.ts";
import { startPlane } from "./plane-server.ts";

const plane = await startPlane({ issues: 2 });
const { call, slug, projectId, sql } = plane;
const W = `/api/workspaces/${slug}`;
const P = `${W}/projects/${projectId}`;
const answer = async (status: number, method: string, path: string, body?: unknown, as?: string | null) => {
  const r = await call(method, path, body, as);
  assert.equal(r.status, status, `${method} ${path}: ${r.status} ${r.text}`);
  return r.json ?? r.text;
};
const signIn = async (name: string, role?: number) => {
  const id = crypto.randomUUID();
  await sql`INSERT INTO users (id, email, username, password_hash) VALUES (${id}, ${`${name}@acme.dev`}, ${name}, ${hashPassword(`${name}-password`)})`;
  if (role) await sql`INSERT INTO workspace_members (id, workspace_id, user_id, role) SELECT ${crypto.randomUUID()}, id, ${id}, ${role} FROM workspaces WHERE slug = ${slug}`;
  return (await answer(200, "POST", "/auth/sign-in", { email: `${name}@acme.dev`, password: `${name}-password` })).access_token as string;
};

try {
  const guest = await signIn("gil", 5);
  const bob = await signIn("bob");

  // A locked page takes no edit but the one that unlocks it.
  const page = (await answer(201, "POST", `${P}/pages`, { name: "Notes", access: 1 })).id;
  assert.equal((await answer(200, "PATCH", `${P}/pages/${page}`, { is_locked: true })).is_locked, true);
  await answer(423, "PATCH", `${P}/pages/${page}`, { name: "Other" });
  assert.equal((await answer(200, "GET", `${P}/pages/${page}`)).name, "Notes");
  assert.equal((await answer(200, "PATCH", `${P}/pages/${page}`, { is_locked: false, name: "Other" })).name, "Other");
  await answer(404, "PATCH", `${P}/pages/zzz`, { name: "x" });
  await answer(403, "POST", `${P}/pages`, { name: "x" }, guest);

  // An intake waits in Triage; accepting it moves its work item to the project's default state, declining does not.
  const states = Object.fromEntries((await answer(200, "GET", `${P}/states`)).map((s: any) => [s.id, s]));
  const item = await answer(200, "POST", `${P}/intake-issues`, { issue: { name: "Broken, \"really\"", priority: "high" } });
  // Triage is not among the states a board shows.
  assert.deepEqual([item.status, item.issue.state_id in states, item.issue.name], [-2, false, "Broken, \"really\""]);
  await answer(422, "PATCH", `${P}/intake-issues/${item.id}`, { status: 7 });
  await answer(200, "PATCH", `${P}/intake-issues/${item.id}`, { status: -1 });
  assert.equal((await answer(200, "GET", `${P}/inbox-issues/${item.id}`)).issue.state_id, item.issue.state_id);
  await answer(200, "PATCH", `${P}/intake-issues/${item.id}`, { status: 1 });
  const accepted = await answer(200, "GET", `${P}/inbox-issues/${item.issue_id}`);
  assert.deepEqual([accepted.status, states[accepted.issue.state_id].default], [1, true]);

  // Reports count one project's work items, and only of a project in this workspace.
  const report = await answer(200, "GET", `${P}/analytics`);
  assert.deepEqual([report.total, report.distribution.priority.find((x: any) => x.name === "high").count], [3, 1]);
  await answer(404, "GET", `${W}/projects/${crypto.randomUUID()}/analytics`);
  assert.equal((await answer(200, "GET", `/api/v1${W.slice(4)}/projects/${projectId}/summary`)).total_issues, 3);

  // An export is a CSV whose values are quoted when they have to be; a guest makes and reads none.
  const made = await answer(201, "POST", `${W}/export-issues`, { project: [projectId] });
  const csv = String(await answer(200, "GET", `${W}/export-issues/${made.id}/download`));
  assert.equal(csv.split("\n").length, made.row_count + 2);
  assert.match(csv, /^ID,Name,Priority,State,State Group,Created At\nCORE-1,/);
  assert.match(csv, /\nCORE-3,"Broken, ""really""",high,/);
  assert.equal((await answer(201, "POST", `${W}/export-issues`, { project: [crypto.randomUUID()] })).row_count, 0);
  for (const [method, path] of [["POST", ""], ["GET", ""], ["GET", `/${made.id}/download`]] as const) await answer(403, method, `${W}/export-issues${path}`, method === "POST" ? {} : undefined, guest);

  // A webhook's secret is shown when it is made and never listed; webhooks are the admins'.
  const hook = await answer(201, "POST", `${W}/webhooks`, { url: "https://example.com/hook", cycle: false });
  assert.deepEqual([hook.cycle, hook.issue], [false, true]);
  assert.match(hook.secret_key, /^plane_wh_[0-9a-f]{64}$/);
  assert.deepEqual((await answer(200, "GET", `${W}/webhooks`)).map((h: any) => [h.id, "secret_key" in h]), [[hook.id, false]]);
  await answer(422, "POST", `${W}/webhooks`, { url: "ftp://example.com" });
  await answer(403, "GET", `${W}/webhooks`, undefined, guest);

  // God Mode is the instance admins'; a saved setting and the instance's name are read back.
  for (const path of ["/admins", "/admins/me", "/configurations", "/workspaces", "/storage"]) {
    await answer(403, "GET", `/api/instances${path}`, undefined, bob);
    await answer(200, "GET", `/api/instances${path}`);
  }
  await answer(401, "GET", "/api/instances/admins", undefined, null);
  assert.deepEqual(await answer(200, "PATCH", "/api/instances/configurations", { ENABLE_SIGNUP: "1", EMAIL_HOST: "smtp.acme.dev" }), { updated: 2 });
  const settings = Object.fromEntries((await answer(200, "GET", "/api/instances/configurations")).map((s: any) => [s.key, s.value]));
  assert.deepEqual([settings.EMAIL_HOST, settings.EMAIL_PORT], ["smtp.acme.dev", "587"]);
  assert.equal((await answer(200, "GET", "/api/instances", undefined, null)).config.enable_signup, true);
  await answer(200, "PATCH", "/api/instances", { instance_name: "Acme" });
  assert.equal((await answer(200, "PATCH", "/api/instances", {})).instance_name, "Acme");
  const open = await answer(200, "GET", "/api/instances", undefined, null);
  assert.deepEqual([open.instance.instance_name, "user_count" in open.instance], ["Acme", false]);
  assert.ok((await answer(200, "GET", "/api/instances/storage")).some((t: any) => t.table === "issues" && t.bytes > 0));
  assert.ok((await answer(200, "GET", "/api/timezones", undefined, null)).timezones.some((z: any) => z.value === "America/Sao_Paulo"));
  console.log("ok project_tools");
} finally {
  await plane.stop();
}
