INSERT INTO modules AS m (id, project_id, workspace_id, name, description, status, start_date, target_date, lead_id, created_by)
SELECT gen_random_uuid(), :project::uuid, :workspace::uuid, COALESCE(NULLIF(body ->> 'name', ''), 'Module'), COALESCE(body ->> 'description', ''),
  COALESCE(NULLIF(body ->> 'status', ''), 'planned'), body ->> 'start_date', body ->> 'target_date',
  COALESCE(body ->> 'lead_id', body ->> 'lead', :user)::uuid, :user::uuid
FROM (SELECT :body::jsonb AS body) new
RETURNING module_answer(m) AS module
