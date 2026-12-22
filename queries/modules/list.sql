SELECT COALESCE(jsonb_agg(module_answer(m) ORDER BY m.sort_order, m.created_at DESC), '[]') AS modules
FROM modules m WHERE m.project_id = :project::uuid AND m.archived_at IS NULL
