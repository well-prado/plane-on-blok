SELECT COALESCE(jsonb_agg(cycle_answer(c, :user::uuid) ORDER BY c.archived_at DESC), '[]') AS cycles
FROM cycles c WHERE c.project_id = :project::uuid AND c.archived_at IS NOT NULL
