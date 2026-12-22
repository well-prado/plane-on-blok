// GET /api/instances tells an anonymous caller only what the sign-in screen needs.
// Runs against a server with an empty database: PLANE_BASE=http://127.0.0.1:3089 bun test plane/tests/instance_public.test.ts
import { expect, test } from "bun:test";

const BASE = process.env.PLANE_BASE;
const json = { accept: "application/json", "content-type": "application/json" };
const get = async (headers: Record<string, string> = {}) => (await fetch(`${BASE}/api/instances/`, { headers })).json() as Promise<any>;
const signUp = (email: string) =>
  fetch(`${BASE}/auth/sign-up/`, { method: "POST", headers: json, body: JSON.stringify({ email, password: "password1" }) });

test.skipIf(!BASE)("anonymous callers learn nothing about the instance; sign-up closes after the first account", async () => {
  expect((await get()).config.enable_signup).toBe(true);
  const { access_token } = (await (await signUp("first@example.com")).json()) as any;

  const anonymous = await get();
  expect(anonymous.config.enable_signup).toBe(false);
  expect(anonymous.instance.is_setup_done).toBe(true);
  for (const key of ["user_count", "whitelist_emails", "current_version", "instance_id"]) expect(anonymous.instance).not.toHaveProperty(key);
  expect(anonymous.config).not.toHaveProperty("slack_client_id");

  const signedIn = await get({ authorization: `Bearer ${access_token}` });
  expect(signedIn.instance.user_count).toBe(1);

  // A stale session must still get the sign-in screen, not an error page.
  expect((await get({ cookie: "session-id=stale" })).instance.is_setup_done).toBe(true);
  expect((await signUp("second@example.com")).status).toBe(401);
});
