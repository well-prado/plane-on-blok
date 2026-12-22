-- `parent` null takes the label out of its group.
UPDATE labels l SET
  name = COALESCE(NULLIF(new.body ->> 'name', ''), l.name),
  color = COALESCE(new.body ->> 'color', l.color),
  description = COALESCE(new.body ->> 'description', l.description),
  parent_id = CASE WHEN new.body ?| ARRAY['parent', 'parent_id'] THEN (SELECT x.id FROM labels x
    WHERE x.id::text = COALESCE(new.body ->> 'parent', new.body ->> 'parent_id') AND x.project_id = l.project_id AND x.id <> l.id) ELSE l.parent_id END,
  sort_order = COALESCE((new.body ->> 'sort_order')::float8, l.sort_order),
  updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE l.id::text = lower(:label) AND l.project_id = :project::uuid
RETURNING label_answer(l) AS label
