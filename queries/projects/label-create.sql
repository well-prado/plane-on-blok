INSERT INTO labels AS l (id, project_id, workspace_id, name, color, description, parent_id, sort_order)
SELECT gen_random_uuid(), :project::uuid, :workspace::uuid, COALESCE(NULLIF(body ->> 'name', ''), 'label'),
  COALESCE(NULLIF(body ->> 'color', ''), '#60646C'), COALESCE(body ->> 'description', ''),
  (SELECT x.id FROM labels x WHERE x.id::text = COALESCE(body ->> 'parent', body ->> 'parent_id') AND x.project_id = :project::uuid),
  COALESCE((SELECT MAX(x.sort_order) + 10000 FROM labels x WHERE x.project_id = :project::uuid), 65535)
FROM (SELECT :body::jsonb AS body) new
RETURNING label_answer(l) AS label
