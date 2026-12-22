-- Each of `labels` is a name, or {name, color}; one without a name is skipped.
INSERT INTO labels (id, workspace_id, project_id, name, color)
SELECT gen_random_uuid(), :workspace::uuid, :project::uuid, l.name, l.color
FROM (
  SELECT CASE jsonb_typeof(x.item) WHEN 'string' THEN x.item #>> '{}' ELSE x.item ->> 'name' END AS name,
    COALESCE(NULLIF(x.item ->> 'color', ''), '#60646C') AS color
  FROM jsonb_array_elements(CASE WHEN jsonb_typeof(:body::jsonb -> 'labels') = 'array' THEN :body::jsonb -> 'labels' ELSE '[]' END) AS x (item)
) l
WHERE l.name <> ''
RETURNING id, name, color
