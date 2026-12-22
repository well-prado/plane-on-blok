import { openBucket } from "../../../lib/attachments/bucket.ts";
import { sent } from "../../../lib/attachments/sent.ts";
import { type BlokCtx, fail, newId, statement, writeAll } from "../../../lib/plane-db/pg.ts";

const MAX_ANNOUNCED = 5 * 1024 * 1024;
/** Images with a place beside a name, read from the address without a workspace. */
const SHOWN_ANYWHERE = new Set(["USER_AVATAR", "USER_COVER", "WORKSPACE_LOGO", "PROJECT_COVER"]);

interface Upload {
  actorId: string;
  workspaceId?: string | null;
  projectId?: string | null;
  issueId?: string | null;
  body: any;
}

export default async function execute({ actorId, workspaceId, projectId, issueId, body }: Upload, ctx: BlokCtx) {
  const { filename, contentType, isFile, bytes } = sent(body);
  // The web app names a file before it sends it, and then its bytes go to asset-receive.
  const announced = !isFile && typeof body?.content !== "string";
  const size = announced ? Number(body?.size ?? 0) : bytes.length;
  if (announced && !(Number.isInteger(size) && size >= 0 && size <= MAX_ANNOUNCED)) fail("invalid_input", "A file may have up to 5 MB.");
  const bucket = announced ? null : openBucket(ctx);
  const id = newId();
  const entity = String(body?.entity_type || "ISSUE_ATTACHMENT");
  const url = SHOWN_ANYWHERE.has(entity) ? `/api/assets/v2/static/${id}/` : `/api/assets/v2/download/${id}/`;
  // In the bucket before the row that names it: a row never points at bytes that are not there.
  const path = bucket ? await bucket.put(`attachments/${workspaceId ?? "user"}/${id}`, bytes, contentType) : `db:file_assets/${id}`;
  const content = bucket || announced ? null : bytes.toString("base64");
  // A cover sent to a workspace names its project, unless that one is still being created.
  const project = projectId ?? (entity === "PROJECT_COVER" ? body?.entity_identifier : null);
  try {
    const row = await writeAll(
      ctx,
      statement`
        INSERT INTO file_assets (id, workspace_id, project_id, issue_id, user_id, entity_type, filename, content_type, size_bytes, disk_path, is_uploaded, content)
        VALUES (${id}::uuid, ${workspaceId}::uuid, (SELECT p.id FROM projects p WHERE p.id::text = lower(${project}::text) AND p.workspace_id = ${workspaceId}::uuid), ${issueId}::uuid, ${actorId}::uuid, ${entity}, ${filename}, ${contentType}, ${size}::int, ${path}, ${!announced}::boolean, decode(${content}::text, 'base64'))
        RETURNING created_at`,
      statement`
        INSERT INTO issue_attachments (id, issue_id, project_id, workspace_id, filename, content_type, size_bytes, storage_key, uploaded_by)
        SELECT id, issue_id, project_id, workspace_id, filename, content_type, size_bytes, ${url}, user_id
        FROM file_assets WHERE id = ${id}::uuid AND issue_id IS NOT NULL AND is_uploaded`,
    );
    return {
      asset_id: id,
      id,
      asset_url: url,
      attributes: { name: filename, type: contentType, size },
      upload_data: { url: announced ? `/api/assets/v2/upload/${id}/` : url, fields: {} },
      is_uploaded: !announced,
      created_at: row.created_at,
    };
  } catch (err) {
    await bucket?.remove(path).catch(() => {});
    throw err;
  }
}
