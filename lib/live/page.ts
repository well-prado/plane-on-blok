import { type BlokCtx, fail, getPg } from "../plane-db/pg.ts";

export interface LivePage {
  actorId: string;
  projectId: string;
  pageId: string;
}

/** The page's id, when it is open to edits and the person may see it: a private page is its owner's alone. */
export async function editablePage(ctx: BlokCtx, { actorId, projectId, pageId }: LivePage): Promise<string> {
  const [page] = await getPg(ctx)`
    SELECT id, is_locked OR archived_at IS NOT NULL AS closed FROM pages
    WHERE id::text = lower(${pageId}) AND project_id = ${projectId}::uuid AND (access = 0 OR owned_by::text = ${actorId})`;
  if (!page) fail("not_found", "Page not found.");
  if (page.closed) fail("page_locked", "The page is locked or archived.");
  return page.id;
}

/** `value` when it is base64 of something; the database would only say that it could not decode it. */
export function base64(value: string): string {
  if (value.length % 4 !== 0 || !/^[A-Za-z0-9+/]+={0,2}$/.test(value)) fail("invalid_input", "Not base64.");
  return value;
}
