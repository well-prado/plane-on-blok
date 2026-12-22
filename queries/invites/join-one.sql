-- Makes the caller a member with the invite's role; who is already one keeps the higher role.
INSERT INTO workspace_members (id, workspace_id, user_id, role, view_props, default_props, issue_props)
SELECT gen_random_uuid(), i.workspace_id, :user::uuid, i.role, default_view_props(), default_view_props(), default_view_props()
FROM workspace_invites i WHERE i.id = :invite::uuid
ON CONFLICT (workspace_id, user_id) DO UPDATE SET role = GREATEST(workspace_members.role, EXCLUDED.role), updated_at = NOW()
