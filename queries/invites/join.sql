-- Makes the caller a member through the picked invites; who is already one keeps the higher role.
INSERT INTO workspace_members (id, workspace_id, user_id, role, view_props, default_props, issue_props)
SELECT gen_random_uuid(), i.workspace_id, u.id, MAX(i.role), default_view_props(), default_view_props(), default_view_props()
FROM users u JOIN workspace_invites i ON lower(i.email) = lower(u.email)
WHERE u.id = :user::uuid AND NOT i.accepted AND :body::jsonb -> 'invitations' ? i.id::text
GROUP BY i.workspace_id, u.id
ON CONFLICT (workspace_id, user_id) DO UPDATE SET role = GREATEST(workspace_members.role, EXCLUDED.role), updated_at = NOW()
