import { openBucket } from "../../../lib/attachments/bucket.ts";
import { sent } from "../../../lib/attachments/sent.ts";
import { type BlokCtx, fail, getPg, newId, statement } from "../../../lib/plane-db/pg.ts";

interface Received {
  actorId: string;
  assetId: string;
  body: any;
}

export default async function execute({ actorId, assetId, body }: Received, ctx: BlokCtx) {
  const { bytes, isFile } = sent(body);
  if (!isFile) fail("invalid_input", "Send the file as a multipart form.");
  const [asset] = await getPg(ctx)`
    SELECT id, workspace_id, content_type FROM file_assets
    WHERE id::text = lower(${assetId}) AND user_id = ${actorId}::uuid AND NOT is_uploaded AND NOT is_deleted`;
  if (!asset) fail("not_found", "No file of yours is waiting to be sent here.");
  const bucket = openBucket(ctx);
  // A key of its own for each try: one that loses the race below removes its bytes, never the winner's.
  const path = bucket
    ? await bucket.put(`attachments/${asset.workspace_id ?? "user"}/${asset.id}/${newId()}`, bytes, asset.content_type)
    : `db:file_assets/${asset.id}`;
  const content = bucket ? null : bytes.toString("base64");
  try {
    await ctx.sql([
      {
        ...statement`
          UPDATE file_assets SET is_uploaded = TRUE, size_bytes = ${bytes.length}::int, disk_path = ${path}, content = decode(${content}::text, 'base64')
          WHERE id = ${asset.id}::uuid AND NOT is_uploaded AND NOT is_deleted`,
        expect: { rows: 1 },
      },
      statement`
        INSERT INTO issue_attachments (id, issue_id, project_id, workspace_id, filename, content_type, size_bytes, storage_key, uploaded_by)
        SELECT id, issue_id, project_id, workspace_id, filename, content_type, size_bytes, '/api/assets/v2/download/' || id || '/', user_id
        FROM file_assets WHERE id = ${asset.id}::uuid AND issue_id IS NOT NULL`,
    ]);
  } catch (err) {
    await bucket?.remove(path).catch(() => {});
    if ((err as { code?: string }).code === "sql_expect_failed") fail("not_found", "This file was already sent.");
    throw err;
  }
  return { id: asset.id, size: bytes.length };
}
