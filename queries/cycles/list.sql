SELECT COALESCE(jsonb_agg(cycle_answer(c) ORDER BY c.sort_order, c.created_at DESC), '[]') AS cycles
FROM cycles c WHERE c.project_id = :project::uuid AND c.archived_at IS NULL
