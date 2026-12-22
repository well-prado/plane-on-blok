import { type BlokCtx, getPg } from "../../../lib/plane-db/pg.ts";

interface VisitInput {
  workspaceId: string;
  userId: string;
  entityName: "issue" | "page" | "project";
  entityId: string;
}

export default async function execute({ workspaceId, userId, entityName, entityId }: VisitInput, ctx: BlokCtx) {
  // At most one write a minute for the same thing: the web app reads an open item again and again.
  const written = await getPg(ctx)`
    INSERT INTO recent_visits AS v (id, workspace_id, user_id, entity_name, entity_identifier)
    VALUES (gen_random_uuid(), ${workspaceId}::uuid, ${userId}::uuid, ${entityName}, ${entityId}::uuid)
    ON CONFLICT (user_id, entity_name, entity_identifier) DO UPDATE SET visited_at = NOW()
    WHERE v.visited_at < NOW() - INTERVAL '1 minute'
    RETURNING id`;
  return { recorded: written.length > 0 };
}
