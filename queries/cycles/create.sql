INSERT INTO cycles AS c (id, project_id, workspace_id, name, description, start_date, end_date, owned_by, created_by)
SELECT gen_random_uuid(), :project::uuid, :workspace::uuid, COALESCE(NULLIF(body ->> 'name', ''), 'Cycle'), COALESCE(body ->> 'description', ''),
  body ->> 'start_date', body ->> 'end_date', COALESCE(body ->> 'owned_by', :user)::uuid, :user::uuid
FROM (SELECT :body::jsonb AS body) new
RETURNING cycle_answer(c) AS cycle
