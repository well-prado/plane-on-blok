UPDATE estimates e SET name = COALESCE(NULLIF(:body::jsonb #>> '{estimate,name}', ''), e.name), type = COALESCE(NULLIF(:body::jsonb #>> '{estimate,type}', ''), e.type),
  updated_by = :user::uuid, updated_at = NOW()
WHERE e.id::text = lower(:estimate) AND e.project_id = :project::uuid
RETURNING e.id
