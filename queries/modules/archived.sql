SELECT COALESCE(jsonb_agg(module_answer(m, :user::uuid) ORDER BY m.archived_at DESC), '[]') AS modules
FROM modules m WHERE m.project_id = :project::uuid AND m.archived_at IS NOT NULL
