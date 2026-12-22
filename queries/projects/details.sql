-- Every project of the workspace the caller may see, archived ones too.
SELECT COALESCE(jsonb_agg(to_jsonb(p) || project_for(p, :user::uuid, :role::int) ORDER BY COALESCE(m.sort_order, p.sort_order), p.created_at), '[]') AS projects
FROM projects p LEFT JOIN project_members m ON m.project_id = p.id AND m.user_id = :user::uuid
WHERE p.workspace_id = :workspace::uuid AND (m.id IS NOT NULL OR :role::int = 20 OR (p.network = 2 AND :role::int > 5))
