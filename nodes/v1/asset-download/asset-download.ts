import { inBucket, openBucket } from "../../../lib/attachments/bucket.ts";
import { type BlokCtx, fail, getPg } from "../../../lib/plane-db/pg.ts";

/** Types a browser renders without running script. SVG is left out on purpose: it can hold script. */
const SAFE_INLINE_TYPES = new Set(["image/png", "image/jpeg", "image/gif", "image/webp", "image/avif", "application/pdf"]);

export default async function execute({ assetId, download = false }: { assetId: string; download?: boolean }, ctx: BlokCtx) {
  const [asset] = await getPg(ctx)`
    SELECT filename, content_type, disk_path, encode(content, 'base64') AS content
    FROM file_assets WHERE id = ${assetId}::uuid AND NOT is_deleted`;
  if (!asset || (asset.content === null && !inBucket(asset.disk_path))) fail("not_found", "Asset not found.");
  const bucket = openBucket(ctx);
  if (asset.content === null && !bucket) fail("upstream_unavailable", "This file is in a bucket, and the app has no `storage` connection.");
  const bytes = asset.content === null ? await bucket!.read(asset.disk_path) : Buffer.from(asset.content, "base64");
  // The uploader picks content_type: only images that cannot run script are shown inline; the rest
  // (HTML, SVG, JS, ...) downloads as a file, so an attachment never runs in Plane's origin.
  const type = asset.content_type.toLowerCase().split(";")[0].trim();
  const inline = SAFE_INLINE_TYPES.has(type);
  return {
    type: inline ? type : "application/octet-stream",
    disposition: `${inline && !download ? "inline" : "attachment"}; filename="${(asset.filename || "file").replace(/[^a-zA-Z0-9._-]/g, "_")}"`,
    base64: bytes!.toString("base64"),
  };
}
