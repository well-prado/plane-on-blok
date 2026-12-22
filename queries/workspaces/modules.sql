SELECT COALESCE(jsonb_agg(module_answer(m, :user::uuid) ORDER BY m.created_at DESC), '[]') AS modules
FROM modules m WHERE m.workspace_id = :workspace::uuid AND m.archived_at IS NULL
