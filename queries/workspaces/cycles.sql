SELECT COALESCE(jsonb_agg(cycle_answer(c, :user::uuid) ORDER BY c.created_at DESC), '[]') AS cycles
FROM cycles c WHERE c.workspace_id = :workspace::uuid AND c.archived_at IS NULL
