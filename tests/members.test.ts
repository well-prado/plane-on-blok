// Who is in a workspace and in its projects, invitations, a person's account and their home page.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/members.test.ts
import assert from "node:assert/strict";
import { hashPassword } from "../lib/session/session.ts";
import { startPlane } from "./plane-server.ts";

const plane = await startPlane({ issues: 2 });
const { call, slug, projectId, issues, sql, userId } = plane;
const W = `/api/workspaces/${slug}`;
const P = `${W}/projects/${projectId}`;
const ask = async (status: number, method: string, path: string, body?: unknown, as?: string | null) => {
  const r = await call(method, path, body, as);
  assert.equal(r.status, status, `${method} ${path}: ${r.status} ${r.text}`);
  return r.json;
};
const signIn = async (name: string, password = `${name}-password`) => (await ask(200, "POST", "/auth/sign-in", { email: `${name}@acme.dev`, password }, null)).access_token;
const person = async (name: string, role?: number) => {
  const id = crypto.randomUUID();
  await sql`INSERT INTO users (id, email, username, display_name, password_hash) VALUES (${id}, ${`${name}@acme.dev`}, ${name}, ${name}, ${hashPassword(`${name}-password`)})`;
  if (role) await ask(201, "POST", `${W}/members`, { email: `${name}@acme.dev`, role });
  return { id, token: await signIn(name) };
};
const roles = async () => Object.fromEntries((await ask(200, "GET", `${W}/members`)).map((m: any) => [m.member.display_name, [m.role, m.is_active]]));

try {
  const bob = await person("bob", 15);
  const eve = await person("eve", 5);

  // An admin gives another role; nobody else does, and nobody to themself.
  assert.deepEqual(await roles(), { Ada: [20, true], bob: [15, true], eve: [5, true] });
  assert.equal((await ask(200, "PATCH", `${W}/members/${eve.id}`, { role: 15 })).role, 15);
  await ask(403, "PATCH", `${W}/members/${eve.id}`, { role: 20 }, bob.token);
  assert.match((await ask(400, "PATCH", `${W}/members/${userId}`, { role: 5 })).message, /your own role/);
  await ask(422, "PATCH", `${W}/members/${eve.id}`, { role: 7 });
  await ask(404, "PATCH", `${W}/members/${crypto.randomUUID()}`, { role: 5 });

  // A guest of the workspace reads nobody's email.
  await ask(200, "PATCH", `${W}/members/${eve.id}`, { role: 5 });
  const asGuest = await ask(200, "GET", `${W}/members`, undefined, eve.token);
  assert.deepEqual(asGuest.filter((m: any) => m.member.email).map((m: any) => m.member.email), ["eve@acme.dev"]);

  // The people of a project: added, given another role, removed.
  const team = await ask(201, "POST", `${P}/members`, { members: [{ member_id: bob.id, role: 15 }, { member_id: eve.id, role: 5 }] });
  assert.deepEqual(team.map((m: any) => m.role), [20, 15, 5]);
  assert.match((await ask(400, "POST", `${P}/members`, { members: [{ member_id: crypto.randomUUID(), role: 15 }] })).message, /members of the workspace/);
  assert.match((await ask(400, "PATCH", `${P}/members/${eve.id}`, { role: 15 })).message, /guest of the workspace/);
  await ask(200, "PATCH", `${P}/members/${bob.id}`, { role: 20 });
  assert.equal((await ask(200, "GET", `${P}/members`)).find((m: any) => m.member === bob.id).role, 20);
  await ask(204, "DELETE", `${P}/members/${eve.id}`);
  assert.equal((await ask(200, "GET", `${P}/members`)).length, 2);
  await ask(404, "DELETE", `${P}/members/${eve.id}`);

  // A member joins an open project by themself, a secret one only as an admin of the workspace; a guest joins none.
  const join = (id: string, as: string, status: number) => ask(status, "POST", `/api/users/me/workspaces/${slug}/projects/invitations`, { project_ids: [id] }, as);
  const secret = (await ask(201, "POST", `${W}/projects`, { identifier: "SEC", name: "Secret", network: 0 })).id;
  await join(secret, bob.token, 403);
  await join(projectId, eve.token, 403);
  await join((await ask(201, "POST", `${W}/projects`, { identifier: "OPEN", name: "Open" })).id, bob.token, 201);

  // Whoever is a project's only admin cannot be sent away, nor leave, before someone else is one.
  const own = (await ask(201, "POST", `${W}/projects`, { identifier: "BOB", name: "Bob's" }, bob.token)).id;
  await sql`UPDATE project_members SET role = 20 WHERE project_id = ${own}::uuid`;
  await ask(201, "POST", `/api/users/me/workspaces/${slug}/projects/invitations`, { project_ids: [own] });
  await sql`UPDATE project_members SET role = 15 WHERE project_id = ${own}::uuid AND user_id <> ${bob.id}::uuid`;
  assert.match((await ask(400, "DELETE", `${W}/members/${bob.id}`)).message, /only admin/);
  assert.match((await ask(400, "POST", `${W}/members/leave`, undefined, bob.token)).message, /only admin/);
  assert.match((await ask(400, "POST", `${W}/projects/${own}/members/leave`, undefined, bob.token)).message, /only admin/);
  await sql`UPDATE project_members SET role = 20 WHERE project_id = ${own}::uuid`;
  await ask(200, "POST", `${W}/projects/${own}/members/leave`, undefined, bob.token);

  // Sent away, bob opens nothing, and his name stays on the list; invited again, he is back.
  await ask(204, "DELETE", `${W}/members/${bob.id}`);
  await ask(403, "GET", W, undefined, bob.token);
  assert.deepEqual((await roles()).bob, [15, false]);
  assert.match((await ask(400, "DELETE", `${W}/members/${userId}`)).message, /leave it instead/);
  assert.match((await ask(400, "POST", `${W}/members/leave`)).message, /only admin/);

  const invite = async (email: string) => (await ask(201, "POST", `${W}/invitations`, { emails: [{ email, role: 5 }] })).invitations[0];
  const back = await invite("bob@acme.dev");
  assert.equal((await ask(200, "PATCH", `${W}/invitations/${back.id}`, { role: 15 })).role, 15);
  assert.equal((await ask(200, "GET", `${W}/invitations/${back.id}`)).email, "bob@acme.dev");
  await ask(403, "GET", `${W}/invitations/${back.id}`, undefined, eve.token);
  const shown = await ask(200, "GET", `${W}/invitations/${back.id}/join`, undefined, null);
  assert.deepEqual([shown.email, shown.workspace.slug, shown.token], ["bob@acme.dev", slug, undefined]);
  await ask(403, "POST", `${W}/invitations/${back.id}/join`, { accepted: false }, eve.token);
  assert.equal((await ask(200, "POST", `${W}/invitations/${back.id}/join`, { accepted: true }, bob.token)).joined, true);
  assert.deepEqual((await roles()).bob, [15, true]);
  const declined = await invite("nobody@acme.dev");
  await sql`UPDATE workspace_invites SET email = 'eve@acme.dev' WHERE id = ${declined.id}::uuid`;
  assert.equal((await ask(200, "POST", `${W}/invitations/${declined.id}/join`, { accepted: false }, eve.token)).joined, false);
  assert.deepEqual((await ask(200, "GET", `${W}/invitations`)).filter((i: any) => i.id === declined.id), []);

  // Home: widgets, sidebar, quick links, stickies and what was opened last are each member's own.
  const widgets = async (as?: string) => Object.fromEntries((await ask(200, "GET", `${W}/home-preferences`, undefined, as)).map((w: any) => [w.key, w.is_enabled]));
  await ask(200, "PATCH", `${W}/home-preferences/recents`, { is_enabled: false });
  assert.equal((await widgets()).recents, false);
  assert.equal((await widgets(bob.token)).recents, true);
  await ask(404, "PATCH", `${W}/home-preferences/nothing`, { is_enabled: false });
  await ask(200, "PATCH", `${W}/sidebar-preferences`, [{ key: "views", is_pinned: true, sort_order: 5 }]);
  assert.deepEqual((await ask(200, "GET", `${W}/sidebar-preferences`)).views, { is_pinned: true, sort_order: 5 });
  assert.equal((await ask(200, "GET", `${W}/sidebar-preferences`, undefined, bob.token)).views.is_pinned, false);

  const link = await ask(201, "POST", `${W}/quick-links`, { url: "plane.so/docs", title: "Docs" });
  assert.equal(link.url, "http://plane.so/docs");
  await ask(409, "POST", `${W}/quick-links`, { url: "http://plane.so/docs" });
  await ask(422, "POST", `${W}/quick-links`, { url: "javascript:alert(1)" });
  assert.equal((await ask(200, "PATCH", `${W}/quick-links/${link.id}`, { title: "Manual" })).title, "Manual");
  await ask(404, "PATCH", `${W}/quick-links/${link.id}`, { title: "Mine" }, bob.token);
  assert.deepEqual((await ask(200, "GET", `${W}/quick-links`)).map((l: any) => l.title), ["Manual"]);
  await ask(204, "DELETE", `${W}/quick-links/${link.id}`);
  assert.deepEqual(await ask(200, "GET", `${W}/quick-links`), []);

  const note = await ask(201, "POST", `${W}/stickies`, { name: "One", description_html: "<p>buy milk</p>" });
  await ask(201, "POST", `${W}/stickies`, { name: "Two" });
  assert.deepEqual((await ask(200, "GET", `${W}/stickies`)).results.map((s: any) => s.name), ["Two", "One"]);
  assert.deepEqual((await ask(200, "GET", `${W}/stickies?query=MILK`)).results.map((s: any) => s.name), ["One"]);
  assert.equal((await ask(200, "PATCH", `${W}/stickies/${note.id}`, { background_color: "blue" })).background_color, "blue");
  await ask(404, "DELETE", `${W}/stickies/${note.id}`, undefined, bob.token);
  await ask(204, "DELETE", `${W}/stickies/${note.id}`);
  assert.equal((await ask(200, "GET", `${W}/stickies`)).total_results, 1);

  await ask(200, "GET", P);
  await ask(200, "GET", `${P}/issues/${issues[0].id}`);
  const visits = await ask(200, "GET", `${W}/recent-visits`);
  assert.deepEqual(visits.map((v: any) => [v.entity_name, v.entity_data.name]), [["issue", "Issue 1"], ["project", "Core"]]);
  assert.equal((await ask(200, "GET", `${W}/recent-visits?entity_name=project`)).length, 1);

  // A member's page.
  await ask(200, "GET", `${W}/user-stats/${userId}`);
  assert.equal((await ask(200, "GET", `${W}/user-profile/${userId}`)).user_data.display_name, "Ada");
  assert.equal((await ask(200, "GET", `${W}/user-issues/${userId}?created_by=${userId}&group_by=priority`)).results.medium.total_results, 2);
  assert.ok((await ask(200, "GET", `${W}/user-activity/${userId}`)).results.length > 0);
  const file = await call("POST", `${W}/user-activity/${userId}/export`, { date: new Date().toISOString().slice(0, 10) });
  assert.match(file.headers.get("content-type")!, /^text\/csv/);
  assert.match(file.text, /^Actor name,.*\r\nAda,CORE - /);

  // The account: a new password needs the old one, and what a person turns off stays off.
  assert.equal((await ask(400, "POST", "/auth/change-password", { old_password: "a guess", new_password: "bob-password-2" }, bob.token)).error, "wrong_password");
  assert.equal((await ask(400, "POST", "/auth/change-password", { old_password: "bob-password", new_password: "short" }, bob.token)).error, "weak_password");
  await ask(401, "POST", "/auth/change-password", { old_password: "bob-password", new_password: "bob-password-2" }, null);
  // It ends every session of bob's, on any device, and opens one here; his API token and other people's sessions stay.
  const mine = (as: string, status = 200) => ask(status, "GET", "/api/users/session", undefined, as);
  const [phone, laptop, eves] = [await signIn("bob"), await signIn("bob"), await signIn("eve")];
  const api = (await ask(201, "POST", "/api/users/api-tokens", { label: "script" }, phone)).token;
  const changed = await call("POST", "/auth/change-password", { old_password: "bob-password", new_password: "bob-password-2" }, laptop);
  assert.deepEqual([changed.status, changed.json], [200, { message: "Password updated successfully" }]);
  for (const ended of [phone, laptop]) await mine(ended, 401);
  await mine(bob.token, 401);
  bob.token = changed.headers.get("set-cookie")!.match(/session-id=([^;]+)/)![1];
  for (const kept of [api, eves, bob.token]) await mine(kept);
  await ask(401, "POST", "/auth/sign-in", { email: "bob@acme.dev", password: "bob-password" }, null);
  await signIn("bob", "bob-password-2");

  // Signing out ends that session for whoever has a copy of it, and no other; never an API token, nor by a forged one.
  const signOut = (path: string, cookie?: string) =>
    fetch(`${plane.base}${path}`, { method: "POST", redirect: "manual", headers: { origin: plane.base, ...(cookie ? { cookie: `session-id=${cookie}` } : {}) } });
  const session = (more = {}) => plane.sign({ sub: bob.id, email: "bob@acme.dev", exp: Math.floor(Date.now() / 1000) + 600, ...more });
  const saved = async () => (await sql`SELECT COUNT(*)::int AS n FROM user_sessions WHERE user_id = ${bob.id}::uuid`)[0].n;
  const before = await saved();
  for (const [path, status, here] of [["/auth/sign-out", 200, await signIn("bob", "bob-password-2")], ["/auth/spaces/sign-out", 302, session({ jti: "here" })]] as const) {
    const there = session({ jti: "there" });
    const [head, body] = there.split(".");
    for (const cookie of [undefined, "stale", `${head}.${body}.AAAA`, api]) assert.equal((await signOut(path, cookie)).status, status);
    for (const kept of [here, there, api]) await mine(kept);
    const out = await signOut(path, here);
    assert.deepEqual([out.status, /session-id=;/.test(out.headers.get("set-cookie") ?? "")], [status, true]);
    await mine(here, 401);
    await mine(there);
  }
  assert.equal(await saved(), before);
  // One opened before the sessions were saved, without an id.
  const old = session();
  await mine(old);
  await signOut("/auth/sign-out", old);
  await mine(old, 401);

  // A sign-in that checked the old password while it was being changed opens nothing.
  let late: Promise<any>;
  await sql.begin(async (tx) => {
    await tx`UPDATE users SET password_hash = ${hashPassword("bob-password-3")} WHERE id = ${bob.id}::uuid`;
    late = call("POST", "/auth/sign-in", { email: "bob@acme.dev", password: "bob-password-2" }, null);
    await Bun.sleep(1500);
  });
  assert.equal((await late!).status, 401);
  await sql`UPDATE users SET password_hash = ${hashPassword("bob-password-2")} WHERE id = ${bob.id}::uuid`;
  await ask(200, "PATCH", "/api/users/me/notification-preferences", { comment: false }, bob.token);
  const settings = await ask(200, "GET", "/api/users/me/notification-preferences", undefined, bob.token);
  assert.deepEqual([settings.comment, settings.mention], [false, true]);
  for (const path of ["/auth/forgot-password", "/auth/magic-generate"]) assert.equal((await ask(400, "POST", path, { email: "bob@acme.dev" }, null)).error, "not_available");

  // Deactivated, a person leaves every workspace; signing in again opens the account.
  assert.match((await ask(400, "DELETE", "/api/users/me")).message, /admin of this Plane/);
  const [{ id: jti }] = await sql`INSERT INTO user_sessions VALUES (gen_random_uuid(), ${bob.id}::uuid, NOW() + INTERVAL '10 minutes') RETURNING id`;
  const tablet = session({ jti });
  await mine(tablet);
  const gone = await call("DELETE", "/api/users/me", undefined, bob.token);
  for (const ended of [bob.token, tablet]) await mine(ended, 401);
  assert.deepEqual([gone.status, /session-id=;/.test(gone.headers.get("set-cookie") ?? "")], [204, true]);
  assert.deepEqual((await roles()).bob, [15, false]);
  assert.deepEqual(await ask(200, "GET", "/api/users/me/workspaces", undefined, await signIn("bob", "bob-password-2")), []);
  assert.equal((await sql`SELECT is_active FROM users WHERE id = ${bob.id}::uuid`)[0].is_active, true);

  // A deleted workspace takes everything with it, and only its admin deletes it.
  await ask(403, "DELETE", W, undefined, eve.token);
  await ask(204, "DELETE", W);
  assert.equal((await sql`SELECT COUNT(*)::int AS n FROM issues`)[0].n, 0);
  console.log("ok members");
} finally {
  await plane.stop();
}
