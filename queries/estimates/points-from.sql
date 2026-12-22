-- The points of an estimate from a place on.
SELECT COALESCE(jsonb_agg(estimate_point_answer(p) ORDER BY p.key), '[]') AS points
FROM estimate_points p JOIN estimates e ON e.id = p.estimate_id
WHERE e.id::text = lower(:estimate) AND e.project_id = :project::uuid AND p.key >= :key::int
