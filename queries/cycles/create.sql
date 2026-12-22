-- A new cycle goes above the project's others.
INSERT INTO cycles AS c (id, project_id, workspace_id, name, description, start_date, end_date, owned_by, created_by, updated_by, sort_order, view_props, logo_props)
SELECT gen_random_uuid(), :project::uuid, :workspace::uuid, COALESCE(NULLIF(body ->> 'name', ''), 'Cycle'), COALESCE(body ->> 'description', ''),
  plane_day(body ->> 'start_date')::text, plane_day(body ->> 'end_date')::text, :user::uuid, :user::uuid, :user::uuid,
  COALESCE((SELECT MIN(x.sort_order) - 10000 FROM cycles x WHERE x.project_id = :project::uuid), 65535),
  edited_object(body, 'view_props', '{}'), edited_object(body, 'logo_props', '{}')
FROM (SELECT :body::jsonb AS body) new
RETURNING cycle_answer(c, :user::uuid) AS cycle
