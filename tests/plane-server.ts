// Boots the Plane port for a test: a fresh Postgres database, `blokctl serve` on a free port, and
// the data the checks read, created through the API as a user would. Nothing outside the run is
// needed (no saved token, no seeded workspace), so a wiped database never breaks the tests.
import { SQL } from "bun";
import { createHmac, randomBytes } from "node:crypto";
import { createServer } from "node:net";
import { join } from "node:path";

export const APP = join(import.meta.dir, "..");
const PG = process.env.PLANE_TEST_PG || "postgres://postgres@127.0.0.1:5432/postgres";
const BLOKCTL = process.env.BLOKCTL || "blokctl";

export interface Answer {
  status: number;
  json: any;
  text: string;
  headers: Headers;
}

export interface Plane {
  base: string;
  token: string;
  userId: string;
  slug: string;
  projectId: string;
  issues: any[];
  call: (method: string, path: string, body?: unknown, token?: string | null) => Promise<Answer>;
  /** A JWT signed with the app's key, for the ones no route makes any more. */
  sign: (claims: object) => string;
  /** The app's database, for the rows no route creates. */
  sql: SQL;
  logs: () => string;
  stop: () => Promise<void>;
}

export function freePort(): Promise<number> {
  return new Promise((resolve, reject) => {
    const srv = createServer();
    srv.once("error", reject);
    srv.listen(0, "127.0.0.1", () => {
      const { port } = srv.address() as { port: number };
      srv.close(() => resolve(port));
    });
  });
}

async function waitReady(base: string, exited: () => number | null, logs: () => string) {
  for (let i = 0; i < 240; i++) {
    if (exited() !== null) throw new Error(`blokctl serve exited with ${exited()}:\n${logs()}`);
    const ok = await fetch(`${base}/ready`).then((r) => r.ok, () => false);
    if (ok) return;
    await Bun.sleep(250);
  }
  throw new Error(`Plane was not ready in 60 s:\n${logs()}`);
}

export async function startPlane({ issues = 55, connections = {} as Record<string, Record<string, string>>, workers = false } = {}): Promise<Plane> {
  const admin = new SQL({ url: PG, max: 1 });
  const db = `plane_e2e_${randomBytes(4).toString("hex")}`;
  await admin.unsafe(`CREATE DATABASE ${db}`);
  const dbUrl = new URL(PG);
  dbUrl.pathname = `/${db}`;

  const port = await freePort();
  const base = `http://127.0.0.1:${port}`;
  const secret = randomBytes(32).toString("hex");
  let out = "";
  const proc = Bun.spawn([BLOKCTL, "serve", "--host", "127.0.0.1", "--port", String(port), "--db", dbUrl.href, ...(workers ? ["--workers"] : [])], {
    cwd: APP,
    env: {
      ...process.env,
      BLOK_JWT_SECRET: secret,
      // A webhook's receiver in a test is on this machine, which `serve` calls for nobody else.
      ...(workers ? { BLOK_HTTP_ALLOW_PRIVATE: "1" } : {}),
      BLOK_CONNECTIONS_JSON: JSON.stringify({ jwt: { secret }, ...connections }),
    },
    stdout: "pipe",
    stderr: "pipe",
  });
  const drain = async (s: ReadableStream<Uint8Array>) => {
    const dec = new TextDecoder();
    for await (const chunk of s) out += dec.decode(chunk, { stream: true });
  };
  void drain(proc.stdout);
  void drain(proc.stderr);

  const sign = (claims: object) => {
    const text = [{ alg: "HS256", typ: "JWT" }, claims].map((part) => Buffer.from(JSON.stringify(part)).toString("base64url")).join(".");
    return `${text}.${createHmac("sha256", secret).update(text).digest("base64url")}`;
  };
  const sql = new SQL({ url: dbUrl.href, max: 1 });
  const stop = async () => {
    await sql.close();
    proc.kill("SIGTERM");
    await proc.exited;
    await admin.unsafe(`DROP DATABASE IF EXISTS ${db} WITH (FORCE)`);
    await admin.close();
  };

  try {
    await waitReady(base, () => proc.exitCode, () => out);
    let token = "";
    const call: Plane["call"] = async (method, path, body, as = token) => {
      const r = await fetch(`${base}${path}`, {
        method,
        redirect: "manual",
        headers: {
          accept: "application/json",
          ...(body === undefined ? {} : { "content-type": "application/json" }),
          ...(as ? { "X-API-Key": as } : {}),
        },
        body: body === undefined ? undefined : JSON.stringify(body),
      });
      const text = await r.text();
      let json: any = null;
      try {
        json = JSON.parse(text);
      } catch {}
      return { status: r.status, json, text, headers: r.headers };
    };
    const made = async (path: string, body: unknown) => {
      const r = await call("POST", path, body);
      if (r.status !== 201) throw new Error(`POST ${path}: ${r.status} ${r.text}`);
      return r.json;
    };

    const slug = "acme";
    const signUp = await made("/auth/sign-up", { email: "ada@acme.dev", password: randomBytes(12).toString("hex"), display_name: "Ada" });
    token = signUp.access_token;
    await made("/api/workspaces", { slug, name: "Acme" });
    const project = await made(`/api/workspaces/${slug}/projects`, { identifier: "CORE", name: "Core" });
    const created: any[] = [];
    for (let i = 1; i <= issues; i++) {
      created.push(await made(`/api/workspaces/${slug}/projects/${project.id}/issues`, { name: `Issue ${i}`, priority: "medium" }));
    }
    // The rest of the run signs in as the API clients do: with a token minted in the workspace.
    const minted = await made(`/api/workspaces/${slug}/api-tokens`, { label: "e2e" });
    token = minted.token;
    return { base, token, userId: signUp.user.id, slug, projectId: project.id, issues: created, call, sign, sql, logs: () => out, stop };
  } catch (err) {
    await stop();
    throw new Error(`${(err as Error).message}\n--- server log ---\n${out.slice(-4000)}`);
  }
}
