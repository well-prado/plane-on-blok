UPDATE estimate_points p SET key = COALESCE((:body::jsonb ->> 'key')::int, p.key), value = COALESCE(NULLIF(:body::jsonb ->> 'value', ''), p.value),
  description = COALESCE(:body::jsonb ->> 'description', p.description), updated_by = :user::uuid, updated_at = NOW()
FROM estimates e WHERE p.id::text = lower(:point) AND p.estimate_id = e.id AND e.id::text = lower(:estimate) AND e.project_id = :project::uuid
RETURNING estimate_point_answer(p) AS point
