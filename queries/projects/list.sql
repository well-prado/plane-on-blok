-- A workspace's live projects, each with the caller's role in it (their workspace role when not in it).
SELECT COALESCE(jsonb_agg(project_answer(p, COALESCE(m.role, :role::int)) ORDER BY p.sort_order, p.created_at), '[]') AS projects
FROM projects p
LEFT JOIN project_members m ON m.project_id = p.id AND m.user_id = :user::uuid
WHERE p.workspace_id = :workspace::uuid AND p.archived_at IS NULL
