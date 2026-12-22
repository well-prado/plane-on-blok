UPDATE labels l SET
  name = COALESCE(new.body ->> 'name', l.name),
  color = COALESCE(new.body ->> 'color', l.color),
  updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE l.id::text = lower(:label) AND l.project_id = :project::uuid
RETURNING label_answer(l) AS label
