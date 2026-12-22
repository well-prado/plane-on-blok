INSERT INTO estimate_points AS p (estimate_id, key, value, description, created_by, updated_by)
SELECT e.id, COALESCE((:body::jsonb ->> 'key')::int, (SELECT COALESCE(MAX(x.key), 0) + 1 FROM estimate_points x WHERE x.estimate_id = e.id)),
  :body::jsonb ->> 'value', COALESCE(:body::jsonb ->> 'description', ''), :user::uuid, :user::uuid
FROM estimates e WHERE e.id::text = lower(:estimate) AND e.project_id = :project::uuid
RETURNING estimate_point_answer(p) AS point
