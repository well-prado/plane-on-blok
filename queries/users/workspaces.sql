SELECT COALESCE(jsonb_agg(workspace_answer(w, m.role) ORDER BY w.created_at), '[]') AS workspaces
FROM workspace_members m JOIN workspaces w ON w.id = m.workspace_id
WHERE m.user_id = :user::uuid
