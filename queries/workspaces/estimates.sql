SELECT COALESCE(jsonb_agg(estimate_answer(e) ORDER BY e.created_at), '[]') AS estimates
FROM estimates e WHERE e.workspace_id = :workspace::uuid
