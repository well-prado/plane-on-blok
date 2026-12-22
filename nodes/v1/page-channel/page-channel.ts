import { type BlokCtx, type Membership, ROLE, getPg, projectRole } from "../../../lib/plane-db/pg.ts";

interface ChannelInput {
  channel: string;
  caller: { subject: string } | null;
}

const PREFIX = "plane-page:";

export default async function execute({ channel, caller }: ChannelInput, ctx: BlokCtx) {
  const closed = { read: false, write: false };
  if (!caller) return closed;
  const [found] = await getPg(ctx)`
    SELECT w.role, m.role AS project_role, p.network
    FROM pages g
    JOIN projects p ON p.id = g.project_id
    JOIN workspace_members w ON w.workspace_id = p.workspace_id AND w.user_id::text = ${caller.subject}
    LEFT JOIN project_members m ON m.project_id = p.id AND m.user_id = w.user_id
    WHERE g.id::text = lower(${channel.slice(PREFIX.length)}) AND (g.access = 0 OR g.owned_by = w.user_id)`;
  const role = found ? projectRole(found as Membership) : null;
  if (role === null) return closed;
  // A locked page keeps `write`: the rule runs once, on joining, and whoever unlocks it has to tell the others.
  return { read: true, write: role >= ROLE.MEMBER };
}
