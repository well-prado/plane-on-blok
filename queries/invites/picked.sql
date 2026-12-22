-- The workspaces the picked invites lead to; an invite sent to someone else does not count.
SELECT COALESCE(jsonb_agg(w.slug ORDER BY i.created_at DESC), '[]') AS joined
FROM users u JOIN workspace_invites i ON lower(i.email) = lower(u.email) JOIN workspaces w ON w.id = i.workspace_id
WHERE u.id = :user::uuid AND NOT i.accepted AND :body::jsonb -> 'invitations' ? i.id::text
