// Personal access tokens, POST /api/users/api-tokens: made by a person for themselves, no
// workspace; the token signs in as them until it expires or they delete it.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/user_tokens.test.ts
import assert from "node:assert/strict";
import { startPlane } from "./plane-server.ts";

const DAY = 86400;
const plane = await startPlane({ issues: 1 });
const { call, slug, userId } = plane;
const T = "/api/users/api-tokens";
const claims = (token: string) => JSON.parse(Buffer.from(token.split(".")[1], "base64url").toString("utf8"));
const create = async (body: unknown, path = T) => {
  const r = await call("POST", path, body);
  assert.equal(r.status, 201, r.text);
  return { ...r.json, claims: claims(r.json.token) };
};

try {
  const cli = await create({ label: "CLI Token", description: "Local dev" });
  assert.deepEqual([cli.user_id, cli.workspace_id, cli.label, cli.description, cli.is_active], [userId, null, "CLI Token", "Local dev", true]);
  assert.deepEqual([cli.claims.sub, cli.claims.jti, cli.claims.kind, cli.claims.ws], [userId, cli.id, "api_token", undefined]);
  assert.equal(cli.claims.exp - cli.claims.iat, 90 * DAY);
  assert.equal(Math.floor(Date.parse(cli.expired_at) / 1000), cli.claims.exp);

  // It signs in as its owner, and is listed without its value.
  const me = await call("GET", "/api/users/me", undefined, cli.token);
  assert.deepEqual([me.status, me.json.id], [200, userId]);
  const listed = (await call("GET", T)).json.find((t: any) => t.id === cli.id);
  assert.deepEqual([listed.label, "token" in listed], ["CLI Token", false]);
  assert.equal((await call("GET", `${T}/${cli.id}`)).json.id, cli.id);

  // It lasts until the asked date, a year at most, also when asked never to expire, and says the date it really ends. A date that is past or no date is refused.
  const asked = new Date(Date.now() + 10 * DAY * 1000).toISOString();
  assert.equal((await create({ label: "Short", expired_at: asked })).claims.exp, Math.floor(Date.parse(asked) / 1000));
  const capped = await create({ label: "Long", expired_at: new Date(Date.now() + 5 * 365 * DAY * 1000).toISOString() });
  assert.equal(capped.claims.exp - capped.claims.iat, 365 * DAY);
  const endless = await create({ expired_at: null });
  assert.deepEqual([endless.label, Date.parse(endless.expired_at) / 1000, endless.claims.exp - endless.claims.iat], ["API Token", endless.claims.exp, 365 * DAY]);
  assert.equal((await call("GET", "/api/users/me", undefined, endless.token)).status, 200);
  assert.equal((await call("GET", `${T}/${endless.id}`)).json.user, userId);
  for (const expired_at of ["2020-01-01T00:00:00Z", "not-a-date"]) {
    const r = await call("POST", T, { label: "Bad", expired_at });
    assert.deepEqual([r.status, r.json.error], [400, "invalid_input"]);
  }
  assert.equal((await call("POST", T, { label: "x" }, null)).status, 401);

  // A workspace's token still names it.
  const scoped = await create({ label: "WS" }, `/api/workspaces/${slug}/api-tokens`);
  assert.ok(scoped.workspace_id);
  assert.equal(scoped.claims.ws, slug);

  // Deleting one cuts its access at once, and only its.
  const other = await create({ label: "Keep" });
  const inWorkspace = `/api/workspaces/${slug}/api-tokens`;
  assert.equal((await call("DELETE", `${inWorkspace}/${cli.id}`)).status, 404, "a personal token is not the workspace's");
  for (const [token, path] of [[cli, T], [scoped, inWorkspace]] as const) {
    assert.equal((await call("GET", "/api/users/me", undefined, token.token)).status, 200);
    const gone = await call("DELETE", `${path}/${token.id}`);
    assert.equal(gone.status, 204, gone.text);
    assert.equal((await call("GET", "/api/users/me", undefined, token.token)).status, 401);
    assert.equal((await call("GET", `${T}/${token.id}`)).status, 404);
    assert.equal((await call("DELETE", `${path}/${token.id}`)).status, 404);
  }
  assert.equal((await call("GET", "/api/users/me", undefined, other.token)).status, 200);

  // A token made before tokens had a `jti` is revoked by its own text.
  const now = Math.floor(Date.now() / 1000);
  const old = { id: crypto.randomUUID(), token: plane.sign({ sub: userId, kind: "api_token", ws: slug, iat: now, exp: now + DAY }) };
  await plane.sql`INSERT INTO api_tokens (id, user_id, label, token) VALUES (${old.id}, ${userId}, 'Old', ${old.token})`;
  assert.equal((await call("GET", "/api/users/me", undefined, old.token)).status, 200);
  assert.equal((await call("DELETE", `${T}/${old.id}`)).status, 204);
  assert.equal((await call("GET", "/api/users/me", undefined, old.token)).status, 401);

  // Nobody deletes someone else's token.
  const theirs = crypto.randomUUID();
  const stranger = (await plane.sql`INSERT INTO users (id, email, username, password_hash) VALUES (${crypto.randomUUID()}, 'other@example.com', 'other', 'x') RETURNING id`)[0].id;
  await plane.sql`INSERT INTO api_tokens (id, user_id, label, token) VALUES (${theirs}, ${stranger}, 'Theirs', 'x')`;
  assert.equal((await call("DELETE", `${T}/${theirs}`)).status, 404);
  assert.equal((await plane.sql`SELECT id FROM api_tokens WHERE id = ${theirs}`).length, 1);
  console.log("ok user_tokens");
} finally {
  await plane.stop();
}
