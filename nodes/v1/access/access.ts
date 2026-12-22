import { type BlokCtx, ROLE, fail, getPg } from "../../../lib/plane-db/pg.ts";

interface AccessInput {
  actorId: string;
  slug: string;
  projectId?: string;
  minRole?: "guest" | "member" | "admin";
}

const MIN_ROLE = { guest: ROLE.GUEST, member: ROLE.MEMBER, admin: ROLE.ADMIN };

export default async function execute(input: AccessInput, ctx: BlokCtx) {
  const { actorId, slug, projectId = null, minRole = "guest" } = input;
  // Ids are compared as text: one that is not a UUID names nothing, and is not a database error.
  const [found] = await getPg(ctx)`
    SELECT w.id AS workspace_id, m.role, p.id AS project_id
    FROM workspaces w
    LEFT JOIN workspace_members m ON m.workspace_id = w.id AND m.user_id::text = ${actorId}
    LEFT JOIN projects p ON p.workspace_id = w.id AND p.id::text = lower(${projectId}::text)
    WHERE w.slug = ${slug}`;
  if (!found) fail("workspace_not_found", `Workspace "${slug}" not found.`);
  if (found.role === null) fail("forbidden", `Not a member of workspace "${slug}".`);
  if (found.role < MIN_ROLE[minRole]) fail("forbidden", `Insufficient role (need >= ${MIN_ROLE[minRole]}).`);
  if (projectId !== null && !found.project_id) fail("project_not_found", `Project "${projectId}" not found.`);
  return { workspaceId: found.workspace_id, projectId: found.project_id, role: found.role };
}
