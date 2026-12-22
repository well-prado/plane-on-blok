SELECT COALESCE(jsonb_agg(intake_answer(n) ORDER BY n.created_at DESC), '[]') AS items, COUNT(*) AS total
FROM intake_issues n WHERE n.project_id = :project::uuid
