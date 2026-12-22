SELECT estimate_answer(e) AS estimate, e.points
FROM estimates e WHERE e.id::text = lower(:estimate) AND e.project_id = :project::uuid
