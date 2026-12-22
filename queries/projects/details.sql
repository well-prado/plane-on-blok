SELECT COALESCE(jsonb_agg(to_jsonb(p) || project_answer(p, COALESCE(m.role, :role::int)) ORDER BY p.created_at DESC), '[]') AS projects
FROM projects p LEFT JOIN project_members m ON m.project_id = p.id AND m.user_id = :user::uuid
WHERE p.workspace_id = :workspace::uuid
