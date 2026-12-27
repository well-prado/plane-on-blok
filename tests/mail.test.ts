// The emails this Plane sends: a link for a new password, an invitation, the code that confirms a new address, a mention
// and a work item given to someone. The provider is a stand-in on this machine, so nothing leaves it.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/mail.test.ts
import assert from "node:assert/strict";
import { hashPassword } from "../lib/session/session.ts";
import { startPlane } from "./plane-server.ts";

interface Mail { from: string; to: string[]; subject: string; html: string; text: string }
const sent: Mail[] = [];
let answer = 200;
const provider = Bun.serve({
  port: 0,
  hostname: "127.0.0.1",
  async fetch(request) {
    assert.equal(request.headers.get("authorization"), "Bearer re_test");
    if (answer !== 200) return Response.json({ name: "invalid_api_key", message: "no" }, { status: answer });
    sent.push((await request.json()) as Mail);
    return Response.json({ id: `m${sent.length}` });
  },
});
const url = "https://plane.acme.dev";
const mail = { apiKey: "re_test", from: "Plane <plane@acme.dev>", url, baseUrl: `http://127.0.0.1:${provider.port}` };

const plane = await startPlane({ issues: 0, workers: true, connections: { mail } });
const { base, call, slug, sql, userId, projectId } = plane;
const W = `/api/workspaces/${slug}`;
const ask = async (status: number, method: string, path: string, body?: unknown, as?: string | null) => {
  const r = await call(method, path, body, as);
  assert.equal(r.status, status, `${method} ${path}: ${r.status} ${r.text}`);
  return r.json;
};
const next = async (count: number) => {
  for (let i = 0; i < 80 && sent.length < count; i++) await Bun.sleep(100);
  await Bun.sleep(200);
  assert.equal(sent.length, count, `${sent.length} emails sent, not ${count}\n${plane.logs().slice(-3000)}`);
  return sent[count - 1];
};
const linkOf = (text: string) => new URL(text.match(/https:\/\/\S+/)![0]);
const forgot = (email: string) => ask(200, "POST", "/auth/forgot-password", { email }, null);
/** As the browser posts the form, and where it is sent. */
const choose = async (link: URL, password: string) => {
  const r = await fetch(`${base}/auth/reset-password/${link.searchParams.get("uidb64")}/${link.searchParams.get("token")}/`, {
    method: "POST",
    redirect: "manual",
    headers: { accept: "text/html", origin: base, "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ password, confirm_password: password, csrfmiddlewaretoken: "x" }),
  });
  assert.equal(r.status, 302, await r.text());
  return r.headers.get("location")!;
};
const signIn = (status: number, email: string, password: string) => ask(status, "POST", "/auth/sign-in", { email, password }, null);

try {
  assert.equal((await ask(200, "GET", "/api/instances", undefined, null)).config.is_smtp_configured, true);

  // A forgotten password: the same answer with or without an account, and an email only to one.
  const said = await forgot(" ADA@acme.dev ");
  const first = await next(1);
  assert.deepEqual([first.to, first.from, first.subject], [["ada@acme.dev"], mail.from, "Choose a new password for Plane"]);
  const old = linkOf(first.text);
  assert.deepEqual([old.origin, old.pathname, old.searchParams.get("email")], [url, "/accounts/reset-password", "ada@acme.dev"]);
  assert.ok(first.html.includes(old.searchParams.get("token")!));
  assert.deepEqual(await forgot("nobody@acme.dev"), said);
  await next(1);

  // In the person's language; the newer link ends the older one, works once, and a weak password keeps it.
  await sql`UPDATE user_profiles SET language = 'pt-BR' WHERE user_id = ${userId}::uuid`;
  await ask(200, "POST", "/auth/spaces/forgot-password", { email: "ada@acme.dev" }, null);
  const second = await next(2);
  assert.equal(second.subject, "Escolha uma nova senha para o Plane");
  const link = linkOf(second.text);
  const invalid = "/accounts/reset-password?error_code=5125";
  assert.equal(await choose(old, "a new password"), invalid);
  const weak = new URL(await choose(link, "short"), url);
  assert.deepEqual([weak.searchParams.get("error_code"), weak.searchParams.get("token")], ["5021", link.searchParams.get("token")]);
  // The new password ends the sessions that were open, and leaves the API tokens (`call` signs in with one).
  await sql`UPDATE users SET password_hash = ${hashPassword("the old password")} WHERE id = ${userId}::uuid`;
  const open = (await signIn(200, "ada@acme.dev", "the old password")).access_token;
  await ask(200, "GET", "/api/users/session", undefined, open);
  assert.equal(await choose(weak, "a new password"), "/");
  await ask(401, "GET", "/api/users/session", undefined, open);
  await ask(200, "GET", "/api/users/session");
  assert.equal(await choose(link, "another password"), invalid);
  await signIn(200, "ada@acme.dev", "a new password");

  // The token is stored only as its hash, stops after an hour, and serves nobody else.
  await forgot("ada@acme.dev");
  const third = linkOf((await next(3)).text);
  const [row] = await sql`SELECT token_hash FROM password_resets`;
  assert.notEqual(row.token_hash, third.searchParams.get("token"));
  const other = new URL(third);
  other.searchParams.set("uidb64", crypto.randomUUID());
  assert.equal(await choose(other, "a new password 2"), invalid);
  await sql`UPDATE password_resets SET expires_at = NOW() - INTERVAL '1 second'`;
  assert.equal(await choose(third, "a new password 2"), invalid);

  // Three an hour for an account: the fourth is answered and not sent.
  assert.deepEqual(await forgot("ada@acme.dev"), said);
  await next(3);

  // An invitation: its link opens the invitation and accepts it, and names are escaped.
  await sql`UPDATE workspaces SET name = 'A <b>big</b> one' WHERE slug = ${slug}`;
  const { invitations } = await ask(201, "POST", `${W}/invitations`, { emails: [{ email: "Bob@acme.dev", role: 15 }, { email: "nobody" }] });
  const letter = await next(4);
  assert.deepEqual([letter.to, letter.subject], [["bob@acme.dev"], "Ada convidou você para A <b>big</b> one no Plane"]);
  assert.ok(letter.html.includes("A &lt;b&gt;big&lt;/b&gt; one") && !letter.html.includes("<b>"));
  const door = linkOf(letter.text);
  assert.deepEqual([door.origin, door.pathname, door.searchParams.get("invitation_id"), door.searchParams.get("slug")], [url, "/workspace-invitations", invitations[0].id, slug]);
  const bob = await ask(201, "POST", "/auth/sign-up", { email: "bob@acme.dev", password: "bob-password" }, null);
  const join = (as: string) => ask(200, "POST", `${W}/invitations/${door.searchParams.get("invitation_id")}/join`, { accepted: true, token: door.searchParams.get("token") }, as);
  assert.equal((await join(bob.access_token)).joined, true);

  // Someone who is in gets no email; someone sent away and invited again gets a link that works.
  await ask(201, "POST", `${W}/invitations`, { emails: [{ email: "bob@acme.dev", role: 15 }] });
  await next(4);
  await ask(204, "DELETE", `${W}/members/${bob.user.id}`);
  await ask(201, "POST", `${W}/invitations`, { emails: [{ email: "bob@acme.dev", role: 15 }] });
  await next(5);
  assert.equal((await join(bob.access_token)).joined, true);

  // Another address: only with the code sent there, five tries, and never one that has an account.
  const code = (email: string, status = 200) => ask(status, "POST", "/api/users/me/email/generate-code", { email }, bob.access_token);
  const change = (status: number, email: string, digits: string) => ask(status, "PATCH", "/api/users/me/email", { email, code: digits }, bob.access_token);
  assert.equal((await code("ada@acme.dev", 409)).error, "email_exists");
  assert.equal((await code("nope", 400)).error, "invalid_email");
  await code("Bob@new.dev");
  const confirm = await next(6);
  assert.deepEqual(confirm.to, ["bob@new.dev"]);
  const digits = confirm.text.match(/^\d{6}$/m)![0];
  const wrong = digits === "000000" ? "111111" : "000000";
  assert.equal((await change(400, "eve@new.dev", digits)).error, "invalid_code");
  for (let i = 0; i < 5; i++) assert.equal((await change(400, "bob@new.dev", wrong)).error, "invalid_code");
  assert.equal((await change(400, "bob@new.dev", digits)).error, "invalid_code");
  await code("bob@new.dev");
  const again = (await next(7)).text.match(/^\d{6}$/m)![0];
  assert.equal((await change(200, "bob@new.dev", again)).email, "bob@new.dev");
  assert.equal((await change(400, "bob@new.dev", again)).error, "invalid_code");
  await signIn(200, "bob@new.dev", "bob-password");
  await signIn(401, "bob@acme.dev", "bob-password");

  // A mention and a work item given to someone: one email for what happened together, a minute later. The other changes
  // of the item, one that was read, one that is turned off, and what someone does to themselves send none.
  const P = `${W}/projects/${projectId}`;
  const soon = () => sql`UPDATE notice_mails SET due_at = NOW()`;
  /** Every email due was sent, or found that it had nothing to say. */
  const settled = async (count: number) => {
    await soon();
    for (let i = 0; i < 160 && (await sql`SELECT 1 FROM notice_mails`).length > 0; i++) await Bun.sleep(250);
    await Bun.sleep(1500);
    assert.equal(sent.length, count, `${sent.length} emails sent, not ${count}: ${sent.slice(7).map((m) => m.subject).join("; ")}\n${plane.logs().slice(-3000)}`);
    return sent[count - 1];
  };
  const mention = (id: string) => `<p>See <b>this</b> <mention-component id="1" entity_identifier="${id}" entity_name="user_mention"></mention-component></p>`;
  const item = await ask(201, "POST", `${P}/issues`, { name: "Fix <it>", assignee_ids: [bob.user.id] });
  await ask(200, "PATCH", `${P}/issues/${item.id}`, { priority: "urgent", description_html: mention(bob.user.id) });
  assert.equal(sent.length, 7);
  const told = await settled(8);
  assert.deepEqual([told.to, told.subject], [["bob@new.dev"], `Ada mentioned you in CORE-${item.sequence_id}: Fix <it>`]);
  assert.ok(told.html.includes("Fix &lt;it&gt;") && told.text.includes(`${url}/${slug}/browse/CORE-${item.sequence_id}/`), told.text);
  await ask(201, "POST", `${P}/issues/${item.id}/comments`, { comment_html: mention(userId) }, bob.access_token);
  const reply = await settled(9);
  assert.deepEqual([reply.to, reply.subject], [["ada@acme.dev"], `bob mencionou você em CORE-${item.sequence_id}: Fix <it>`]);
  assert.match(reply.text, /“See this/);

  const give = async (who: string, as?: string) => ask(201, "POST", `${P}/issues`, { name: "Another", assignee_ids: [who] }, as);
  await give(bob.user.id);
  assert.match((await settled(10)).subject, /^Ada assigned CORE-\d+ to you: Another$/);
  await give(userId);
  await settled(10);
  await give(bob.user.id);
  await ask(200, "POST", `${W}/users/notifications/mark-all-read`, {}, bob.access_token);
  await settled(10);
  await ask(200, "PATCH", "/api/users/me/notification-preferences", { property_change: false }, bob.access_token);
  await give(bob.user.id);
  await ask(200, "PATCH", `${P}/issues/${item.id}`, { description_html: "<p></p>" });
  await ask(200, "PATCH", `${P}/issues/${item.id}`, { description_html: mention(bob.user.id) });
  assert.match((await settled(11)).subject, /mentioned you/);
  // An agent's account has an address no mail reaches.
  await ask(200, "PATCH", "/api/users/me/notification-preferences", { property_change: true }, bob.access_token);
  await sql`UPDATE users SET email = 'bob@agents.local' WHERE id = ${bob.user.id}::uuid`;
  await give(bob.user.id);
  await settled(11);

  // The admin's test says what the provider refused.
  const test = (status: number, as?: string) => ask(status, "POST", "/api/instances/email-credentials-check", { receiver_email: "ada@acme.dev" }, as);
  await test(200);
  await next(12);
  await test(403, bob.access_token);
  answer = 401;
  assert.equal((await test(502)).error, "unauthorized");
  console.log("ok mail");
} finally {
  await plane.stop();
  provider.stop(true);
}
