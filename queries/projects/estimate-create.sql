INSERT INTO estimates AS e (id, project_id, workspace_id, name, description, type, points)
SELECT gen_random_uuid(), :project::uuid, :workspace::uuid, COALESCE(NULLIF(body ->> 'name', ''), 'Points'),
  COALESCE(body ->> 'description', ''), COALESCE(NULLIF(body ->> 'type', ''), 'points'), COALESCE(NULLIF(body -> 'points', 'null'), '[]')
FROM (SELECT :body::jsonb AS body) new
RETURNING estimate_answer(e) AS estimate
