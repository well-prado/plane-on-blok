// Several people editing one page: the routes a live editor reads and writes, who may use
// them, and that a text written through the rest of the API is never lost. The Yjs side is tested in
// Plane's editor package (front/patches/0004-*); here a change is any bytes.
import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { type Plane, startPlane } from "./plane-server.ts";

let plane: Plane;
let pages: string;
let bob: { id: string; token: string };
const b64 = (text: string) => Buffer.from(text).toString("base64");

const read = async (page: string, after = 0, token?: string | null) => plane.call("GET", `${pages}/${page}/live?after=${after}`, undefined, token);
const change = (page: string, update: string, revs: object = {}, token?: string | null) =>
  plane.call("POST", `${pages}/${page}/live/updates`, { update: b64(update), ...revs }, token);
const save = (page: string, upto: number, html: string, name = "Plan") =>
  plane.call("POST", `${pages}/${page}/live/document`, { upto, document: b64(`doc ${upto}`), html, name });
const make = async (body: object): Promise<string> => (await plane.call("POST", pages, body)).json.id;
const first = { html_rev: 1, name_rev: 1 };

beforeAll(async () => {
  plane = await startPlane({ issues: 0 });
  pages = `/api/workspaces/${plane.slug}/projects/${plane.projectId}/pages`;
  const id = crypto.randomUUID();
  await plane.sql`INSERT INTO users (id, email, username, password_hash) VALUES (${id}, 'bob@acme.dev', 'bob', 'x')`;
  await plane.sql`INSERT INTO workspace_members (id, workspace_id, user_id, role) SELECT gen_random_uuid(), id, ${id}, 15 FROM workspaces`;
  bob = { id, token: plane.sign({ sub: id, exp: Math.floor(Date.now() / 1000) + 600 }) };
}, 90_000);
afterAll(() => plane?.stop());

describe("a page's live document", () => {
  test("one editor brings the text in, the others read it, and a save folds the changes", async () => {
    const page = await make({ name: "Plan", description_html: "<p>v1</p>" });
    const opened = await read(page);
    expect(opened.status).toBe(200);
    expect(opened.json).toMatchObject({ seq: 0, state: null, updates: [], can_edit: true, html: { rev: 1, value: "<p>v1</p>" }, name: { rev: 1, value: "Plan" } });

    const both = await Promise.all([change(page, "seed", first), change(page, "seed", first, bob.token)]);
    expect(both.map((r) => r.json.accepted).sort()).toEqual([false, true]);
    expect((await change(page, "a", {}, bob.token)).json).toEqual({ accepted: true, seq: 2 });
    expect((await read(page, 1)).json).toMatchObject({ seq: 2, updates: [b64("a")], html: null, name: null });

    expect((await save(page, 1, "<p>v2</p>", "Plan B")).json).toEqual({ saved: true });
    expect((await read(page)).json).toMatchObject({ seq: 2, state_seq: 1, state: b64("doc 1"), updates: [b64("a")] });
    expect((await read(page, 1)).json).toMatchObject({ state: null, updates: [b64("a")] });
    expect((await plane.call("GET", `${pages}/${page}`)).json).toMatchObject({ name: "Plan B", description_html: "<p>v2</p>" });
    const document = await plane.call("GET", `${pages}/${page}/description/`);
    expect(document.headers.get("content-type")).toBe("application/octet-stream");
    expect(document.text).toBe("doc 1");
  });

  test("changes made at once each get their own number, with none missing", async () => {
    const page = await make({ name: "Busy" });
    const seqs = (await Promise.all(Array.from({ length: 40 }, (_, i) => change(page, `c${i}`, {}, i % 2 ? bob.token : undefined)))).map((r) => r.json.seq);
    expect(seqs.sort((a, b) => a - b)).toEqual(Array.from({ length: 40 }, (_, i) => i + 1));
    expect((await read(page)).json.updates).toHaveLength(40);
  });

  test("a text written through the API comes back as outside content, and is not saved over", async () => {
    const page = await make({ name: "Plan", description_html: "<p>v1</p>" });
    await change(page, "seed", first);
    expect((await plane.call("PATCH", `${pages}/${page}/description/`, { description_html: "<p>api</p>" })).status).toBe(200);
    expect((await save(page, 1, "<p>editor</p>")).json).toEqual({ saved: false });
    const seen = (await read(page, 1)).json;
    expect(seen).toMatchObject({ html: { rev: 2, value: "<p>api</p>" }, name: null });
    expect((await change(page, "merge", { html_rev: 2 })).json.accepted).toBe(true);
    expect((await save(page, 2, "<p>api</p><p>editor</p>")).json).toEqual({ saved: true });
    expect((await read(page, 2)).json.html).toBeNull();
  });

  test("a long page is saved", async () => {
    const page = await make({ name: "Long" });
    await change(page, "seed", first);
    const html = `<p>${"word ".repeat(600_000)}</p>`;
    expect((await save(page, 1, html)).json).toEqual({ saved: true });
  }, 30_000);

  test("typing keeps no runs with the text in them", async () => {
    const [{ n }] = await plane.sql`SELECT COUNT(*)::int AS n FROM blok_runs WHERE workflow_id LIKE 'workflows/pages/live%'`;
    expect(n).toBe(0);
  });
});

describe("who may", () => {
  test("nobody writes a locked or archived page, whoever has it open", async () => {
    const page = await make({ name: "Plan" });
    await change(page, "seed", first);
    await plane.call("POST", `${pages}/${page}/lock/`);
    expect((await read(page)).json).toMatchObject({ can_edit: false, is_locked: true });
    expect((await change(page, "x")).status).toBe(423);
    expect((await save(page, 1, "<p>x</p>")).status).toBe(423);
    expect((await plane.call("PATCH", `${pages}/${page}/description/`, { description_html: "<p>x</p>" })).status).toBe(423);
  });

  test("a private page is its owner's alone", async () => {
    const page = await make({ name: "Mine", access: 1 });
    expect((await read(page)).status).toBe(200);
    expect((await read(page, 0, bob.token)).status).toBe(404);
    expect((await change(page, "x", {}, bob.token)).status).toBe(404);
    expect((await plane.call("GET", `${pages}/${page}/description/`, undefined, bob.token)).status).toBe(404);
  });

  test("a guest reads and does not write; a stranger does neither", async () => {
    const page = await make({ name: "Plan" });
    await plane.sql`UPDATE workspace_members SET role = 5 WHERE user_id = ${bob.id}`;
    // A guest opens only the projects they were added to.
    expect((await read(page, 0, bob.token)).status).toBe(403);
    await plane.sql`INSERT INTO project_members (id, workspace_id, project_id, user_id, role) SELECT gen_random_uuid(), workspace_id, id, ${bob.id}, 5 FROM projects WHERE id = ${plane.projectId}`;
    expect((await read(page, 0, bob.token)).json.can_edit).toBe(false);
    expect((await change(page, "x", {}, bob.token)).status).toBe(403);
    await plane.sql`DELETE FROM workspace_members WHERE user_id = ${bob.id}`;
    expect((await read(page, 0, bob.token)).status).toBe(403);
    expect((await read(page, 0, null)).status).toBe(401);
  });

  test("the realtime channel of a page takes those who can open it, and nobody else", async () => {
    const join = (page: string, user?: string) =>
      new Promise<string>((resolve) => {
        const cookie = user && `session-id=${plane.sign({ sub: user, exp: Math.floor(Date.now() / 1000) + 600 })}`;
        const url = `${plane.base.replace("http", "ws")}/__blok/realtime/ws/plane-page:${page}`;
        const ws = new WebSocket(url, { headers: cookie ? { cookie } : {} } as any);
        ws.onopen = () => { resolve("open"); ws.close(); };
        ws.onerror = () => resolve("refused");
      });
    const shared = await make({ name: "Plan" });
    const mine = await make({ name: "Mine", access: 1 });
    expect(await join(shared, plane.userId)).toBe("open");
    expect(await join(mine, plane.userId)).toBe("open");
    expect(await join(shared)).toBe("refused");
    expect(await join(crypto.randomUUID(), plane.userId)).toBe("refused");

    // Bob was left out of the workspace above: he comes back as a member.
    expect(await join(shared, bob.id)).toBe("refused");
    await plane.sql`DELETE FROM project_members WHERE user_id = ${bob.id}`;
    await plane.sql`INSERT INTO workspace_members (id, workspace_id, user_id, role) SELECT gen_random_uuid(), id, ${bob.id}, 15 FROM workspaces`;
    expect(await join(shared, bob.id)).toBe("open");
    expect(await join(mine, bob.id)).toBe("refused");
  });
});
