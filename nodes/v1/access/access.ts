import { type BlokCtx, ROLE, fail, getPg } from "../../../lib/plane-db/pg.ts";

interface AccessInput {
  actorId: string;
  slug: string;
  projectId?: string;
  issueId?: string;
  minRole?: "guest" | "member" | "admin";
}

const SECRET = 0; // a project's `network`
const MIN_ROLE = { guest: ROLE.GUEST, member: ROLE.MEMBER, admin: ROLE.ADMIN };

export default async function execute(input: AccessInput, ctx: BlokCtx) {
  const { actorId, slug, projectId = null, issueId = null, minRole = "guest" } = input;
  // Ids are compared as text: one that is not a UUID names nothing, and is not a database error.
  const [found] = await getPg(ctx)`
    SELECT w.id AS workspace_id, m.role, p.id AS project_id, p.network, x.role AS project_role,
      i.id IS NULL OR p.guest_view_all_features OR i.created_by::text = ${actorId} AS open_to_guests
    FROM workspaces w
    LEFT JOIN workspace_members m ON m.workspace_id = w.id AND m.user_id::text = ${actorId}
    LEFT JOIN projects p ON p.workspace_id = w.id AND p.id::text = lower(${projectId}::text)
    LEFT JOIN project_members x ON x.project_id = p.id AND x.user_id::text = ${actorId}
    LEFT JOIN issues i ON i.project_id = p.id AND i.id::text = lower(${issueId}::text)
    WHERE w.slug = ${slug}`;
  if (!found) fail("workspace_not_found", `Workspace "${slug}" not found.`);
  if (found.role === null) fail("forbidden", `Not a member of workspace "${slug}".`);
  if (projectId !== null && !found.project_id) fail("project_not_found", `Project "${projectId}" not found.`);
  // An admin of the workspace runs all of its projects. For anyone else, what counts in a project is
  // their role in it, never above a guest's for a guest of the workspace, and one they are not in opens
  // only when it is public, and never to a guest.
  let role: number = found.role;
  if (found.project_id && role < ROLE.ADMIN) {
    if (found.project_role !== null) role = role === ROLE.GUEST ? ROLE.GUEST : found.project_role;
    else if (found.network === SECRET || role === ROLE.GUEST) fail("forbidden", "Not a member of this project.");
  }
  if (role < MIN_ROLE[minRole]) fail("forbidden", `Insufficient role (need >= ${MIN_ROLE[minRole]}).`);
  if (role === ROLE.GUEST && !found.open_to_guests) fail("forbidden", "A guest sees only the work items they created.");
  return { workspaceId: found.workspace_id, projectId: found.project_id, role };
}
