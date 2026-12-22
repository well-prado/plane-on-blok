-- One point of an estimate by its id or key, or only the id asked for when it has no such point.
SELECT COALESCE((
  SELECT estimate_point_answer(p) FROM estimate_points p WHERE p.estimate_id = e.id AND :point IN (p.id::text, p.key::text) LIMIT 1
), jsonb_build_object('id', :point::text)) AS point
FROM estimates e WHERE e.id::text = lower(:estimate) AND e.project_id = :project::uuid
