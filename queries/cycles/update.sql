UPDATE cycles c SET
  name = COALESCE(new.body ->> 'name', c.name),
  description = COALESCE(new.body ->> 'description', c.description),
  start_date = COALESCE(new.body ->> 'start_date', c.start_date),
  end_date = COALESCE(new.body ->> 'end_date', c.end_date),
  updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE c.id::text = lower(:cycle) AND c.project_id = :project::uuid
RETURNING cycle_answer(c) AS cycle
