import { openBucket } from "../../../lib/attachments/bucket.ts";
import { type BlokCtx, fail, getPg } from "../../../lib/plane-db/pg.ts";

/** The way back from a bucket: run it until `left` is 0, and no file needs the bucket any more. */
export default async function execute({ limit }: { limit: number }, ctx: BlokCtx) {
  const sql = getPg(ctx);
  const bucket = openBucket(ctx);
  // Files a person deleted go too: Postgres keeps theirs as well.
  const rows = await sql`
    SELECT id, disk_path, size_bytes FROM file_assets
    WHERE content IS NULL AND starts_with(disk_path, 'bucket:') ORDER BY id LIMIT ${limit}::int`;
  // Without the connection, 200 says that no file was left behind in the bucket.
  if (rows.length && !bucket) fail("upstream_unavailable", "Files are still in the bucket, and the app has no `storage` connection to read them.");
  const failed: string[] = [];
  for (const { id, disk_path, size_bytes } of rows) {
    const bytes = await bucket!.read(disk_path).catch(() => null);
    if (bytes?.length !== Number(size_bytes)) {
      failed.push(id);
      continue;
    }
    await sql`
      UPDATE file_assets SET content = decode(${bytes.toString("base64")}, 'base64'), disk_path = 'db:file_assets/' || id
      WHERE id = ${id}::uuid AND disk_path = ${disk_path}`;
  }
  const [{ left }] = await sql`
    SELECT COUNT(*)::int AS left FROM file_assets WHERE content IS NULL AND starts_with(disk_path, 'bucket:')`;
  return { moved: rows.length - failed.length, left, failed };
}
