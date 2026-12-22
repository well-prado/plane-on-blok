// What a change of a work item tells: the inbox of who made, was given or follows it, and the webhooks.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/notifications.test.ts
import assert from "node:assert/strict";
import { createHmac } from "node:crypto";
import { hashPassword } from "../lib/session/session.ts";
import { startPlane } from "./plane-server.ts";

interface Received {
  path: string;
  headers: Headers;
  text: string;
  json: any;
}
const received: Received[] = [];
const receiver = Bun.serve({
  port: 0,
  hostname: "127.0.0.1",
  async fetch(req) {
    const text = await req.text();
    const { pathname: path } = new URL(req.url);
    received.push({ path, headers: req.headers, text, json: JSON.parse(text) });
    if (path === "/broken") return new Response("no", { status: 500 });
    if (path === "/gone") return new Response("no", { status: 410 });
    return Response.json({ ok: true });
  },
});
const plane = await startPlane({ issues: 1, workers: true });
const { call, slug, projectId, issues, sql, userId } = plane;
const W = `/api/workspaces/${slug}`;
const P = `${W}/projects/${projectId}`;
const I = `${P}/issues/${issues[0].id}`;
const ask = async (status: number, method: string, path: string, body?: unknown, as?: string | null) => {
  const r = await call(method, path, body, as);
  assert.equal(r.status, status, `${method} ${path}: ${r.status} ${r.text}`);
  return r.json;
};
const until = async <T>(what: string, found: () => Promise<T | undefined | false> | T | undefined | false): Promise<T> => {
  for (let i = 0; i < 180; i++) {
    const got = await found();
    if (got) return got;
    await Bun.sleep(250);
  }
  throw new Error(`Waited 45 s for ${what}\n${plane.logs().slice(-3000)}`);
};
const person = async (name: string, role: number) => {
  const id = crypto.randomUUID();
  await sql`INSERT INTO users (id, email, username, display_name, password_hash) VALUES (${id}, ${`${name}@acme.dev`}, ${name}, ${name}, ${hashPassword(`${name}-password`)})`;
  await ask(201, "POST", `${W}/members`, { email: `${name}@acme.dev`, role });
  await ask(201, "POST", `${P}/members`, { members: [{ member_id: id, role }] });
  return { id, token: (await ask(200, "POST", "/auth/sign-in", { email: `${name}@acme.dev`, password: `${name}-password` }, null)).access_token };
};
const N = `${W}/users/notifications`;
const inbox = async (as?: string, filter = "") => (await ask(200, "GET", `${N}?per_page=100${filter}`, undefined, as)).results;
const lines = (list: any[]) => list.map((n) => `${n.triggered_by_details.display_name} ${n.data.issue_activity.verb} ${n.data.issue_activity.field}`);

try {
  const bob = await person("bob", 15);
  const eve = await person("eve", 15);
  const mention = (id: string) => `<p>Look <mention-component id="1" entity_identifier="${id}" entity_name="user_mention"></mention-component></p>`;

  // Whoever is given an item is told, and never the one who did it.
  await ask(200, "PATCH", I, { assignee_ids: [bob.id] });
  await ask(200, "PATCH", I, { priority: "urgent" });
  const told = await inbox(bob.token);
  assert.ok(lines(told).includes("Ada updated priority"), lines(told).join("; "));
  assert.deepEqual(await inbox(), []);
  const change = told.find((n: any) => n.data.issue_activity.field === "priority");
  assert.deepEqual([change.data.issue_activity.old_value, change.data.issue_activity.new_value, change.data.issue.identifier, change.data.issue.sequence_id], ["medium", "urgent", "CORE", 1]);
  assert.equal((await inbox(bob.token, "&type=assigned")).length, told.length);
  assert.deepEqual(await inbox(bob.token, "&type=created"), []);
  assert.deepEqual(await inbox(eve.token), []);

  // A comment tells who made the item; a mention goes to its own tab, and who is mentioned follows the item.
  await ask(201, "POST", `${I}/comments`, { comment_html: mention(eve.id) }, bob.token);
  assert.deepEqual(lines(await inbox()), ["bob created comment"]);
  assert.deepEqual(await inbox(eve.token), []);
  const [named] = await inbox(eve.token, "&mentioned=true");
  assert.deepEqual([named.is_mentioned_notification, named.data.issue_activity.field], [true, "comment"]);
  const unread = await ask(200, "GET", `${N}/unread`, undefined, eve.token);
  assert.deepEqual([unread.total_unread_notifications_count, unread.mention_unread_notifications_count], [0, 1]);
  await ask(200, "PATCH", I, { name: "Renamed" });
  assert.deepEqual(lines(await inbox(eve.token)), ["Ada updated name"]);
  await ask(200, "PATCH", I, { description_html: mention(bob.id) });
  await ask(200, "PATCH", I, { description_html: `${mention(bob.id)}<p>more</p>` });
  assert.equal((await inbox(bob.token, "&mentioned=true")).length, 1);

  // Read, archived and snoozed ones, each way and back.
  const one = `${N}/${change.id}`;
  assert.ok((await ask(200, "POST", `${one}/read`, undefined, bob.token)).read_at);
  assert.equal((await ask(200, "DELETE", `${one}/read`, undefined, bob.token)).read_at, null);
  await ask(200, "POST", `${one}/archive`, undefined, bob.token);
  assert.deepEqual((await inbox(bob.token, "&archived=true")).map((n: any) => n.id), [change.id]);
  await ask(200, "DELETE", `${one}/archive`, undefined, bob.token);
  await ask(200, "PATCH", one, { snoozed_till: new Date(Date.now() + 3600_000).toISOString() }, bob.token);
  assert.deepEqual((await inbox(bob.token, "&snoozed=true")).map((n: any) => n.id), [change.id]);
  await ask(200, "PATCH", one, { snoozed_till: null }, bob.token);
  await ask(404, "POST", `${one}/read`, undefined, eve.token);
  await ask(200, "POST", `${N}/mark-all-read`, {}, bob.token);
  assert.deepEqual(await inbox(bob.token, "&read=false"), []);

  // Who is no longer in the project is told nothing more.
  await ask(204, "DELETE", `${W}/members/${eve.id}`);
  const before = (await sql`SELECT COUNT(*)::int AS n FROM notifications WHERE receiver_id = ${eve.id}::uuid`)[0].n;
  await ask(200, "PATCH", I, { priority: "low" });
  assert.equal((await sql`SELECT COUNT(*)::int AS n FROM notifications WHERE receiver_id = ${eve.id}::uuid`)[0].n, before);

  // A webhook: signed, with the item as it is; only its admins read it, and its secret is shown once.
  const hook = await ask(201, "POST", `${W}/webhooks`, { url: `${receiver.url}ok`, cycle: false });
  assert.match(hook.secret_key, /^plane_wh_/);
  await ask(403, "GET", `${W}/webhooks/${hook.id}`, undefined, bob.token);
  assert.equal((await ask(200, "GET", `${W}/webhooks/${hook.id}`)).secret_key, undefined);
  const broken = await ask(201, "POST", `${W}/webhooks`, { url: `${receiver.url}broken`, project: false, issue: false, module: false, cycle: false });
  const gone = await ask(201, "POST", `${W}/webhooks`, { url: `${receiver.url}gone`, project: false, issue: false, module: false, cycle: false });

  await ask(200, "PATCH", I, { priority: "high" });
  await ask(201, "POST", `${I}/comments`, { comment_html: "<p>Hé, done</p>" });
  await ask(201, "POST", `${P}/cycles`, { name: "Not sent" });
  const module = await ask(201, "POST", `${P}/modules`, { name: "Sent" });
  await ask(204, "DELETE", I);
  const at = (path: string, event: string, action: string) => until(`${event} ${action} at ${path}`, () => received.find((r) => r.path === path && r.json.event === event && r.json.action === action));
  const edit = await until("the edit", () => received.find((r) => r.json.activity?.field === "priority"));
  assert.deepEqual([edit.json.event, edit.json.action, edit.json.webhook_id, edit.json.workspace_slug, edit.json.activity.new_value, edit.json.activity.actor.id],
    ["issue", "updated", hook.id, slug, "high", userId]);
  assert.equal(edit.headers.get("x-plane-signature"), createHmac("sha256", hook.secret_key).update(edit.text).digest("hex"));
  assert.deepEqual([edit.headers.get("x-plane-event"), edit.headers.get("content-type")], ["issue", "application/json"]);
  assert.match(edit.headers.get("x-plane-delivery")!, /^[0-9a-f-]{36}$/);
  await at("/ok", "issue_comment", "created");
  assert.equal((await at("/ok", "module", "created")).json.data.id, module.id);
  assert.deepEqual((await at("/ok", "issue", "deleted")).json.data, { id: issues[0].id });
  assert.ok(!received.some((r) => r.json.event === "cycle"));

  const logs = await until("the log", async () => (await ask(200, "GET", `${W}/webhook-logs/${hook.id}`)).find((l: any) => l.event_type === "module"));
  assert.deepEqual([logs.response_status, logs.response_body, logs.retry_count], ["200", '{"ok": true}', 0]);

  // A receiver that breaks is tried again later, one that refuses is not; six failures in a row turn a webhook off.
  await at("/broken", "issue_comment", "created");
  await at("/gone", "issue_comment", "created");
  const waiting = (id: string) => sql`SELECT attempts, due_at > NOW() AS later FROM webhook_deliveries WHERE webhook_id = ${id}::uuid`;
  const [failed] = await until("the failure", async () => (await ask(200, "GET", `${W}/webhook-logs/${broken.id}`)).length > 0 && (await waiting(broken.id)));
  assert.deepEqual([failed.attempts, failed.later], [1, true]);
  await until("the refusal", async () => (await ask(200, "GET", `${W}/webhook-logs/${gone.id}`))[0]?.response_status === "410" && (await waiting(gone.id)).length === 0);
  await sql`UPDATE webhook_deliveries SET attempts = 5, due_at = NOW() WHERE webhook_id = ${broken.id}::uuid`;
  await until("the webhook to be turned off", async () => (await ask(200, "GET", `${W}/webhooks/${broken.id}`)).is_active === false);
  assert.equal((await waiting(broken.id)).length, 0);
  assert.equal((await ask(200, "PATCH", `${W}/webhooks/${broken.id}`, { is_active: true })).is_active, true);
  console.log("ok notifications");
} finally {
  await plane.stop();
  receiver.stop(true);
}
