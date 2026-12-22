SELECT e.id, estimate_answer(e) AS estimate, estimate_answer(e) -> 'points' AS points
FROM estimates e WHERE e.id::text = lower(:estimate) AND e.project_id = :project::uuid
