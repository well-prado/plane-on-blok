-- One point of an estimate by its id or key, or only the id asked for when it has no such point.
SELECT COALESCE((
  SELECT p.point FROM jsonb_array_elements(e.points) p (point) WHERE :point IN (p.point ->> 'id', p.point ->> 'key') LIMIT 1
), jsonb_build_object('id', :point::text)) AS point
FROM estimates e WHERE e.id::text = lower(:estimate) AND e.project_id = :project::uuid
