-- The body is Plane's (`estimate` and `estimate_points`) or flat (`name`, `type`, `points`).
INSERT INTO estimates (id, project_id, workspace_id, name, description, type, last_used, created_by, updated_by)
SELECT gen_random_uuid(), :project::uuid, :workspace::uuid, COALESCE(NULLIF(body ->> 'name', ''), 'Points'), COALESCE(body ->> 'description', ''),
  COALESCE(NULLIF(body ->> 'type', ''), 'points'), COALESCE((body ->> 'last_used')::boolean, FALSE), :user::uuid, :user::uuid
FROM (SELECT CASE jsonb_typeof(:body::jsonb -> 'estimate') WHEN 'object' THEN :body::jsonb -> 'estimate' ELSE :body::jsonb END AS body) new
RETURNING id
