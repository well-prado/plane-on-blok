// A member of one workspace reaches nothing of another by its id: files, work items, comments,
// webhooks, people and invitations; a reaction to a comment is kept.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/workspace_scope.test.ts
import assert from "node:assert/strict";
import { hashPassword } from "../lib/session/session.ts";
import { startPlane } from "./plane-server.ts";

const plane = await startPlane({ issues: 2 });
const { call, slug, projectId, issues, sql, userId } = plane;
const W = `/api/workspaces/${slug}`;
const P = `${W}/projects/${projectId}`;
const [first, second] = issues.map((i) => i.id);
const answer = async (status: number, method: string, path: string, body?: unknown, as?: string) => {
  const r = await call(method, path, body, as);
  assert.equal(r.status, status, `${method} ${path}: ${r.status} ${r.text}`);
  return r.json;
};
const signIn = async (name: string) => {
  const id = crypto.randomUUID();
  await sql`INSERT INTO users (id, email, username, password_hash) VALUES (${id}, ${`${name}@acme.dev`}, ${name}, ${hashPassword(`${name}-password`)})`;
  return { id, token: (await answer(200, "POST", "/auth/sign-in", { email: `${name}@acme.dev`, password: `${name}-password` })).access_token as string };
};

try {
  const { token: bob, id: bobId } = await signIn("bob");
  const { token: eve, id: eveId } = await signIn("eve");
  await answer(201, "POST", "/api/workspaces", { slug: "beta", name: "Beta" }, bob);
  const B = "/api/workspaces/beta";
  const O = `${B}/projects/${(await answer(201, "POST", `${B}/projects`, { identifier: "BETA" }, bob)).id}`;

  // Files: Bob cannot read, copy, delete or restore Ada's through his own workspace.
  const A = `/api/assets/v2/workspaces`;
  const file = (await answer(201, "POST", `${P}/issues/${first}/issue-attachments`, { name: "a.txt", type: "text/plain", content: "a" })).id;
  await answer(404, "DELETE", `${A}/beta/${file}`, undefined, bob);
  await answer(404, "PATCH", `${A}/beta/${file}/restore`, undefined, bob);
  await answer(404, "POST", `${A}/beta/restore/${file}`, undefined, bob);
  await answer(404, "POST", `${A}/beta/duplicate-assets/${file}`, undefined, bob);
  for (const path of [`${A}/beta/download/${file}`, `/api/assets/v2/static/${file}`, `/api/users/file-assets/${file}`]) await answer(404, "GET", path, undefined, bob);
  assert.deepEqual(await answer(200, "GET", `${A}/beta/check/${file}`, undefined, bob), { exists: false, asset: null });
  await answer(404, "POST", `${O}/issues/${first}/issue-attachments`, { name: "x.txt", content: "x" }, bob);
  assert.equal((await answer(200, "GET", `${P}/issues/${first}/issue-attachments`)).length, 1);
  assert.equal((await answer(200, "GET", `${A}/${slug}/check/${file}`)).exists, true);
  const copy = await answer(200, "POST", `${A}/${slug}/duplicate-assets/${file}`);
  assert.notEqual(copy.id, file);
  await answer(204, "DELETE", `${A}/${slug}/${file}`);
  assert.equal((await answer(200, "GET", `${P}/issues/${first}/issue-attachments`)).length, 0);
  await answer(404, "DELETE", `${A}/${slug}/${file}`);
  assert.deepEqual(await answer(200, "PATCH", `${A}/${slug}/${file}/restore`), { restored: true, id: file });

  // Work items, their comments and dates.
  const comment = (await answer(201, "POST", `${P}/issues/${first}/comments`, { comment_html: "<p>hi</p>" })).id;
  await answer(404, "POST", `${O}/issues/${first}/subscribe`, undefined, bob);
  await answer(404, "GET", `${O}/issues/${first}/meta`, undefined, bob);
  await answer(404, "GET", `${O}/issues/${first}/comments/${comment}`, undefined, bob);
  await answer(404, "POST", `${O}/comments/${comment}/reactions`, { reaction: "128077" }, bob);
  assert.deepEqual(await answer(200, "POST", `${O}/issue-dates`, { updates: [{ id: first, target_date: "2027-01-01" }] }, bob), { message: "Issues updated successfully" });
  assert.notEqual((await answer(200, "GET", `${P}/issues/${first}`)).target_date, "2027-01-01", "another workspace's item keeps its date");
  assert.deepEqual(await answer(200, "POST", `${P}/issue-dates`, { updates: [{ id: first, target_date: "2027-01-01" }] }), { message: "Issues updated successfully" });
  assert.equal((await answer(200, "GET", `${P}/issues/${first}`)).target_date, "2027-01-01");
  assert.equal((await answer(200, "GET", `${W}/work-items/CORE-1`)).id, first);
  await answer(404, "GET", `${B}/work-items/CORE-1`, undefined, bob);

  // A reaction to a comment is one per person and emoji, and comes with the comment.
  const R = `${P}/comments/${comment}/reactions`;
  const reaction = await answer(201, "POST", R, { reaction: "128077" });
  assert.deepEqual([reaction.comment, reaction.actor, reaction.reaction], [comment, userId, "128077"]);
  assert.equal((await answer(201, "POST", R, { reaction: "128077" })).id, reaction.id);
  await answer(422, "POST", R, {});
  assert.deepEqual((await answer(200, "GET", R)).map((r: any) => r.id), [reaction.id]);
  const listed = async () => (await answer(200, "GET", `${P}/issues/${first}/history?activity_type=issue-comment`))[0].comment_reactions;
  assert.deepEqual((await listed()).map((r: any) => [r.actor, r.reaction]), [[userId, "128077"]]);
  await answer(204, "DELETE", `${R}/128077`);
  assert.deepEqual(await listed(), []);

  // People, webhooks and invitations of a workspace are for its own members.
  await answer(404, "GET", `${B}/user-profile/${userId}`, undefined, bob);
  assert.equal((await answer(200, "GET", `${W}/user-profile/${userId}`)).user_data.email, "ada@acme.dev");
  const hook = (await answer(201, "POST", `${W}/webhooks`, { url: "https://example.com" })).id;
  await answer(404, "POST", `${B}/webhooks/${hook}/regenerate`, undefined, bob);
  assert.match((await answer(200, "POST", `${W}/webhooks/${hook}/regenerate`)).secret_key, /^plane_wh_[0-9a-f]{64}$/);

  // An invitation is taken once, by whom it was sent to or who holds its token; it never lowers a role.
  const [invite] = (await answer(201, "POST", `${W}/invitations`, { emails: [{ email: "bob@acme.dev", role: 5 }] })).invitations;
  await answer(403, "POST", `${W}/invitations/${invite.id}/join`, {}, eve);
  assert.deepEqual(await answer(200, "POST", `${W}/invitations/${invite.id}/join`, {}, bob), { joined: true, workspace_slug: slug });
  await answer(404, "POST", `${W}/invitations/${invite.id}/join`, {}, bob);
  await answer(403, "GET", W, undefined, eve);
  // A guest reads the projects they were added to, and neither archives a project nor changes a webhook.
  await answer(403, "GET", P, undefined, bob);
  await sql`INSERT INTO project_members (id, workspace_id, project_id, user_id, role) SELECT gen_random_uuid(), workspace_id, id, ${bobId}, 5 FROM projects WHERE id = ${projectId}`;
  await answer(200, "GET", P, undefined, bob);
  await answer(403, "POST", `${P}/archive`, undefined, bob);
  await answer(403, "POST", `${W}/webhooks/${hook}/regenerate`, undefined, bob);
  await answer(403, "DELETE", `${A}/${slug}/${file}`, undefined, bob);
  assert.deepEqual(await answer(200, "GET", `/api/users/me/workspaces/${slug}/projects/invitations`, undefined, bob), []);
  const note = (await answer(201, "POST", `${W}/stickies`, { name: "Mine" })).id;
  await answer(404, "GET", `${W}/stickies/${note}`, undefined, bob);

  // Relations, pages and the default state change what they say they change.
  await answer(201, "POST", `${P}/issues/${first}/issue-relation`, { relation_type: "blocking", issues: [second] });
  await answer(204, "POST", `${P}/issues/${first}/remove-relation`, { related_issue: second });
  assert.equal((await sql`SELECT 1 FROM issue_relations WHERE issue_id = ${first} AND related_issue_id = ${second}`).length, 0);
  const page = (await answer(201, "POST", `${P}/pages`, { name: "Page" })).id;
  assert.equal((await answer(201, "POST", `${P}/pages/${page}/duplicate`)).name, "Page (Copy)");
  await answer(204, "POST", `${P}/pages/${page}/access`, { access: 1 });
  assert.equal((await answer(200, "GET", `${P}/pages/${page}`)).access, 1);
  const states = await answer(200, "GET", `${P}/states`);
  const todo = states.find((s: any) => !s.default);
  await answer(204, "POST", `${P}/states/${todo.id}/mark-default`);
  assert.deepEqual((await answer(200, "GET", `${P}/states`)).filter((s: any) => s.default).map((s: any) => s.id), [todo.id]);
  assert.equal((await answer(400, "POST", "/api/users/me/email/generate-code", {})).error, "not_available");
  assert.ok(bobId && eveId);
  console.log("ok workspace_scope");
} finally {
  await plane.stop();
}
