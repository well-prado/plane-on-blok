SELECT COALESCE(jsonb_agg(page_answer(p) ORDER BY p.updated_at DESC), '[]') AS pages FROM pages p WHERE p.project_id = :project::uuid AND p.archived_at IS NULL
