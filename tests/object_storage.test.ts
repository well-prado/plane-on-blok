// Attachments in BLOK's own S3 server: boots `blokctl objects serve` and the Plane port
// with its `storage` connection.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/object_storage.test.ts
import assert from "node:assert/strict";
import { randomBytes } from "node:crypto";
import { mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { freePort, startPlane } from "./plane-server.ts";

const BLOKCTL = process.env.BLOKCTL || "blokctl";
const data = mkdtempSync(join(tmpdir(), "plane-objects-"));
const port = await freePort();

const objects = (...args: string[]) => {
  const run = Bun.spawnSync([BLOKCTL, "objects", ...args, "--data", data]);
  if (run.exitCode !== 0) throw new Error(run.stderr.toString());
  return run.stdout.toString();
};
const serve = async () => {
  const proc = Bun.spawn([BLOKCTL, "objects", "serve", "--data", data, "--listen", `127.0.0.1:${port}`], { stderr: "ignore" });
  for (let i = 0; i < 200; i++) {
    if (await fetch(`http://127.0.0.1:${port}/-/health`).then((r) => r.ok, () => false)) return proc;
    await Bun.sleep(50);
  }
  throw new Error("blokctl objects did not start");
};

objects("buckets", "add", "plane");
const key = JSON.parse(objects("keys", "add", "--bucket", "plane", "--json"));
let store = await serve();
const plane = await startPlane({
  issues: 1,
  connections: {
    storage: { endpoint: `http://127.0.0.1:${port}`, bucket: "plane", accessKeyId: key.accessKeyId, secretAccessKey: key.secretAccessKey },
  },
});

try {
  const { base, token, projectId, issues, sql } = plane;
  const headers = { "X-API-Key": token };
  const upload = (bytes: Uint8Array) => {
    const form = new FormData();
    form.append("asset", new Blob([bytes], { type: "image/png" }), "shot.png");
    return fetch(`${base}/api/workspaces/acme/projects/${projectId}/issues/${issues[0].id}/issue-attachments/`, { method: "POST", headers, body: form });
  };
  const download = (url: string) => fetch(`${base}${url}`, { headers });

  const image = new Uint8Array(randomBytes(3_000_000));
  const made = await upload(image);
  assert.equal(made.status, 201, await made.clone().text());
  const { asset_url: url, id } = (await made.json()) as any;
  const got = await download(url);
  assert.equal(got.status, 200);
  assert.equal(got.headers.get("content-type"), "image/png");
  assert.ok(Buffer.from(await got.arrayBuffer()).equals(Buffer.from(image)), "The bytes must come back as sent");
  const [row] = await sql`SELECT content IS NULL AS empty, disk_path FROM file_assets WHERE id = ${id}`;
  assert.ok(row.empty && row.disk_path.startsWith("bucket:attachments/"), "The bytes must be in the bucket, not in Postgres");
  assert.equal((await fetch(`${base}${url}`)).status, 401, "An attachment is not public");
  console.log("✔ 1. A 3 MB attachment is stored in the bucket and comes back whole");

  // The way the web app sends one: announced, then its bytes to the address it got.
  const big = new Uint8Array(randomBytes(5_000_000));
  const announce = (size: number) =>
    plane.call("POST", `/api/assets/v2/workspaces/acme/projects/${projectId}/issues/${issues[0].id}/attachments/`, { name: "big.bin", type: "", size });
  const send = (url: string, bytes: Uint8Array) => {
    const form = new FormData();
    form.append("file", new Blob([bytes]), "big.bin");
    return fetch(`${base}${url}`, { method: "POST", headers, body: form });
  };
  const { json: web } = await announce(big.length);
  assert.equal((await send(web.upload_data.url, big)).status, 204);
  assert.ok(Buffer.from(await (await download(web.asset_url)).arrayBuffer()).equals(Buffer.from(big)));
  const [kept] = await sql`SELECT content IS NULL AS empty, disk_path FROM file_assets WHERE id = ${web.asset_id}`;
  assert.ok(kept.empty && kept.disk_path.startsWith("bucket:attachments/"));
  console.log("✔ 1b. A 5 MB file sent the web app's way is in the bucket too");

  const empty = await upload(new Uint8Array());
  assert.equal(empty.status, 201);
  assert.equal((await (await download(((await empty.json()) as any).asset_url)).arrayBuffer()).byteLength, 0);
  console.log("✔ 2. An empty file");

  const old = Buffer.from("stored before the bucket");
  const oldId = crypto.randomUUID();
  await sql`INSERT INTO file_assets (id, filename, content_type, size_bytes, disk_path, content) VALUES (${oldId}, 'old.txt', 'text/plain', ${old.length}, ${`db:file_assets/${oldId}`}, ${old})`;
  assert.equal(await (await download(`/api/assets/v2/download/${oldId}/`)).text(), old.toString());
  console.log("✔ 3. A file stored in Postgres before is still served");

  store.kill();
  await store.exited;
  assert.equal((await download(url)).status, 503);
  assert.equal((await upload(image)).status, 503);
  const [{ count }] = await sql`SELECT count(*)::int AS count FROM file_assets WHERE size_bytes = ${image.length}`;
  assert.equal(count, 1, "An upload that failed leaves no row");
  const { json: waiting } = await announce(3);
  assert.equal((await send(waiting.upload_data.url, new Uint8Array(3))).status, 503);
  store = await serve();
  assert.equal((await send(waiting.upload_data.url, new Uint8Array(3))).status, 204, "The same file can be sent again");
  assert.equal((await download(url)).status, 200);
  console.log("✔ 4. Store down: 503 and no half-made attachment; back up: served again");

  // The way back to Postgres, which an instance admin runs until `left` is 0.
  const moveBack = async () => {
    const answer = await plane.call("POST", "/api/instances/storage/attachments-to-database", { limit: 10 });
    assert.equal(answer.status, 200, answer.text);
    return answer.json;
  };
  assert.deepEqual(await moveBack(), { moved: 4, left: 0, failed: [] }); // the image, the empty one and the two sent the web app's way
  store.kill();
  await store.exited;
  const back = await download(url);
  assert.equal(back.status, 200);
  assert.ok(Buffer.from(await back.arrayBuffer()).equals(Buffer.from(image)));
  store = await serve();
  console.log("✔ 5. Every file goes back to Postgres and is served with the store off");

  // One bit of the file changes on the disk.
  const later = (await (await upload(image)).json()) as any;
  const blobs = readdirSync(join(data, "blobs"), { recursive: true, withFileTypes: true }).filter((f) => f.isFile() && f.name !== "lock");
  for (const file of blobs) {
    const path = join(file.parentPath, file.name);
    const raw = readFileSync(path);
    if (raw.length < image.length) continue;
    raw[1000] ^= 1;
    writeFileSync(path, raw);
  }
  assert.equal((await download(later.asset_url)).status, 503, "Damaged bytes must never be served");
  assert.deepEqual(await moveBack(), { moved: 0, left: 1, failed: [later.id] });
  console.log("✔ 6. A damaged disk answers an error, never wrong bytes, and nothing damaged goes to Postgres");
} finally {
  await plane.stop();
  store.kill();
  await store.exited;
  rmSync(data, { recursive: true, force: true });
}
