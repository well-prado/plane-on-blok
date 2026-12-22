UPDATE modules m SET
  name = COALESCE(new.body ->> 'name', m.name),
  description = COALESCE(new.body ->> 'description', m.description),
  status = COALESCE(NULLIF(new.body ->> 'status', ''), m.status),
  start_date = COALESCE(new.body ->> 'start_date', m.start_date),
  target_date = COALESCE(new.body ->> 'target_date', m.target_date),
  updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE m.id::text = lower(:module) AND m.project_id = :project::uuid
RETURNING module_answer(m) AS module
