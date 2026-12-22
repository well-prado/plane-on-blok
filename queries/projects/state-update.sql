UPDATE states s SET
  name = COALESCE(new.body ->> 'name', s.name),
  color = COALESCE(new.body ->> 'color', s.color),
  description = COALESCE(new.body ->> 'description', s.description),
  state_group = COALESCE(NULLIF(new.body ->> 'group', ''), s.state_group),
  sequence = COALESCE((new.body ->> 'sequence')::float8, s.sequence),
  updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE s.id::text = lower(:state) AND s.project_id = :project::uuid
RETURNING state_answer(s) AS state
