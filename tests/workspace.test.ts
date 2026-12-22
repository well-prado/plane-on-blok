// Workspaces, accounts, drafts, invitations, page history and what a member of one workspace may not
// reach in another: SQL routes behind plane/access@1.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/workspace.test.ts
import assert from "node:assert/strict";
import { hashPassword } from "../lib/session/session.ts";
import { startPlane } from "./plane-server.ts";

const plane = await startPlane({ issues: 2 });
const { call, slug, projectId, issues, sql, userId } = plane;
const W = `/api/workspaces/${slug}`;
const P = `${W}/projects/${projectId}`;
const answer = async (status: number, method: string, path: string, body?: unknown, as?: string) => {
  const r = await call(method, path, body, as);
  assert.equal(r.status, status, `${method} ${path}: ${r.status} ${r.text}`);
  return r.json;
};

try {
  await sql`INSERT INTO users (id, email, username, password_hash) VALUES (${crypto.randomUUID()}, 'bob@acme.dev', 'bob', ${hashPassword("bob-password")})`;
  const bob = (await answer(200, "POST", "/auth/sign-in", { email: "bob@acme.dev", password: "bob-password" })).access_token;

  // A workspace starts with its creator as admin; its address is taken once, whatever the case.
  const beta = await answer(201, "POST", "/api/workspaces", { slug: "Beta", name: "Beta" }, bob);
  assert.deepEqual([beta.slug, beta.role, beta.total_members], ["beta", 20, 1]);
  assert.equal((await answer(409, "POST", "/api/workspaces", { slug: "BETA" })).error, "slug_taken");
  assert.deepEqual(await answer(200, "GET", "/api/workspace-slug-check?slug=Beta"), { status: false });
  assert.equal((await answer(200, "GET", "/api/users/me/settings", undefined, bob)).workspace.last_workspace_slug, "beta");

  // Bob is an admin of his own workspace, and reaches nothing of this one through it.
  const B = "/api/workspaces/beta";
  const own = (await answer(201, "POST", `${B}/projects`, { identifier: "BETA" }, bob)).id;
  const draft = (await answer(201, "POST", `${W}/draft-issues`, { project_id: projectId, name: "Draft" })).id;
  const hook = (await answer(201, "POST", `${W}/webhooks`, { url: "https://example.com" })).id;
  const module = (await answer(201, "POST", `${P}/modules`, { name: "M" })).id;
  const page = (await answer(201, "POST", `${P}/pages`, { name: "Page" })).id;
  await sql`INSERT INTO webhook_logs (id, webhook_id, event_type, request_body, response_status) VALUES (${crypto.randomUUID()}, ${hook}, 'issue', '{}', 200)`;
  await answer(403, "GET", W, undefined, bob);
  await answer(403, "GET", `/api/users/me/workspaces/${slug}/project-roles`, undefined, bob);
  await answer(404, "POST", `${B}/draft-issues`, { project_id: projectId }, bob);
  await answer(404, "POST", `${B}/draft-issues/${draft}/to-issue`, undefined, bob);
  const O = `${B}/projects/${own}`;
  await answer(404, "POST", `${O}/issues/${issues[0].id}/reactions`, { reaction: "1f680" }, bob);
  await answer(404, "POST", `${O}/issues/${issues[0].id}/issue-subscribers`, undefined, bob);
  await answer(404, "POST", `${O}/modules/${module}/module-links`, { url: "https://example.com" }, bob);
  await answer(404, "POST", `${O}/pages/${page}/lock`, undefined, bob);
  assert.deepEqual(await answer(200, "GET", `${O}/pages/${page}/versions`, undefined, bob), []);
  assert.deepEqual(await answer(200, "GET", `${B}/webhooks/${hook}/logs`, undefined, bob), []);
  assert.equal((await answer(200, "GET", `${W}/webhooks/${hook}/logs`)).length, 1);
  assert.equal((await answer(200, "POST", `${O}/bulk-delete-issues`, { issue_ids: [issues[0].id] }, bob)).deleted, 0);

  // Only an admin invites: an invitation carries a role, and its token lets its bearer in with it.
  const [invite] = (await answer(201, "POST", `${W}/invitations`, { emails: [{ email: "BOB@acme.dev", role: 15 }, { email: "nobody" }] })).invitations;
  assert.deepEqual([invite.email, invite.role], ["bob@acme.dev", 15]);
  assert.equal((await answer(200, "GET", "/api/users/me/workspaces/invitations", undefined, bob))[0].id, invite.id);
  assert.deepEqual(await answer(200, "POST", "/api/users/me/workspaces/invitations", { invitations: [invite.id] }), { joined: [] });
  assert.deepEqual(await answer(200, "POST", "/api/users/me/workspaces/invitations", { invitations: [invite.id] }, bob), { joined: [slug] });
  await answer(403, "GET", `${W}/invitations`, undefined, bob);
  await answer(403, "POST", `${W}/invitations`, { email: "x@acme.dev", role: 20 }, bob);
  assert.deepEqual((await answer(200, "GET", `${W}/members`)).map((m: any) => m.role), [20, 15]);

  // Drafts become work items once; a transfer moves what a cycle left open.
  assert.equal((await answer(200, "GET", `${W}/draft-issues`)).total_results, 1);
  assert.equal((await answer(200, "POST", `${W}/draft-issues/${draft}/to-issue`)).is_draft, false);
  await answer(404, "POST", `${W}/draft-issues/${draft}/to-issue`);
  const [from, to] = [await answer(201, "POST", `${P}/cycles`, { name: "1" }), await answer(201, "POST", `${P}/cycles`, { name: "2" })];
  await answer(201, "POST", `${P}/cycles/${from.id}/cycle-issues`, { issues: issues.map((i) => i.id) });
  await answer(404, "POST", `${P}/cycles/${from.id}/transfer-issues`, { new_cycle_id: crypto.randomUUID() });
  assert.equal((await answer(200, "POST", `${P}/cycles/${from.id}/transfer-issues`, { new_cycle_id: to.id })).transferred, 2);
  assert.equal((await answer(200, "GET", `${P}/cycles/${from.id}/cycle-issues`)).total_results, 0);
  assert.equal((await answer(200, "GET", `${P}/cycles/${to.id}/cycle-issues`)).total_results, 2);

  // Each edit of a page's text is kept as a version.
  await answer(200, "PATCH", `${P}/pages/${page}/description`, { description_html: "<p>1</p>" });
  await answer(200, "PATCH", `${P}/pages/${page}/description`, { description_html: "<p>2</p>" });
  assert.deepEqual((await answer(200, "GET", `${P}/pages/${page}/versions`)).map((v: any) => v.description_html), ["<p>2</p>", "<p>1</p>"]);

  // What a person sets on their profile and on the workspace's view stays.
  assert.equal((await answer(200, "PATCH", "/api/users/me/profile", { language: "pt-BR", theme: { theme: "dark" } })).language, "pt-BR");
  assert.deepEqual((await answer(200, "GET", "/api/users/me/profile")).theme, { theme: "dark" });
  await answer(200, "PATCH", `${W}/user-properties`, { display_filters: { layout: "list" } });
  assert.equal((await answer(200, "GET", `${W}/user-properties`)).display_filters.layout, "list");
  const found = (await answer(200, "GET", `${W}/search?search=core-1`)).results;
  assert.deepEqual([found.issue.length, found.project.length, found.issue[0].workspace__slug], [1, 0, slug]);
  assert.equal((await answer(200, "GET", `${W}/workspace-members/me`)).member, userId);
  console.log("workspace: ok");
} finally {
  await plane.stop();
}
