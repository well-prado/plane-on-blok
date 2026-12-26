-- Invites each address of `emails` ([{email, role}]), or the one in `email`; inviting again only changes the role,
-- and opens the invitation again for someone who left the workspace.
INSERT INTO workspace_invites AS i (id, workspace_id, email, role, token, invited_by)
SELECT DISTINCT ON (lower(btrim(a.item ->> 'email'))) gen_random_uuid(), :workspace::uuid, lower(btrim(a.item ->> 'email')),
  COALESCE((a.item ->> 'role')::int, 15), replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''), :user::uuid
FROM jsonb_array_elements(
  CASE WHEN jsonb_typeof(:body::jsonb -> 'emails') = 'array' THEN :body::jsonb -> 'emails' ELSE jsonb_build_array(:body::jsonb) END
) AS a (item)
WHERE a.item ->> 'email' LIKE '%@%'
ON CONFLICT (workspace_id, email) DO UPDATE SET role = EXCLUDED.role, invited_by = EXCLUDED.invited_by, accepted = i.accepted AND EXISTS (
  SELECT 1 FROM workspace_members m JOIN users u ON u.id = m.user_id WHERE m.workspace_id = i.workspace_id AND m.is_active AND lower(u.email) = lower(i.email))
RETURNING i.id, i.workspace_id, i.email, i.role, i.token, i.accepted, i.invited_by, plane_time(i.created_at) AS created_at
