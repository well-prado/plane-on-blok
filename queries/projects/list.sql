-- The live projects of a workspace the caller may see, each as they have it: a secret one only when
-- they are in it (or run the workspace), and a guest only the ones they are in.
SELECT COALESCE(jsonb_agg(project_for(p, :user::uuid, :role::int) ORDER BY COALESCE(m.sort_order, p.sort_order), p.created_at), '[]') AS projects
FROM projects p
LEFT JOIN project_members m ON m.project_id = p.id AND m.user_id = :user::uuid
WHERE p.workspace_id = :workspace::uuid AND p.archived_at IS NULL AND (m.id IS NOT NULL OR :role::int = 20 OR (p.network = 2 AND :role::int > 5))
