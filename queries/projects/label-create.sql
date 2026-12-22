INSERT INTO labels AS l (id, project_id, workspace_id, name, color, description, parent_id)
SELECT gen_random_uuid(), :project::uuid, :workspace::uuid, COALESCE(NULLIF(body ->> 'name', ''), 'label'),
  COALESCE(NULLIF(body ->> 'color', ''), '#60646C'), COALESCE(body ->> 'description', ''), (body ->> 'parent')::uuid
FROM (SELECT :body::jsonb AS body) new
RETURNING label_answer(l) AS label
