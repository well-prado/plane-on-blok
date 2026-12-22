-- Whether an asked date would leave a work item starting after it ends.
SELECT EXISTS (SELECT 1 FROM jsonb_array_elements(CASE WHEN jsonb_typeof(:body::jsonb -> 'updates') = 'array' THEN :body::jsonb -> 'updates' ELSE '[]' END) AS u (item)
  JOIN issues i ON i.id::text = lower(u.item ->> 'id') AND i.project_id = :project::uuid
  WHERE left(COALESCE(u.item ->> 'start_date', i.start_date), 10) > left(COALESCE(u.item ->> 'target_date', i.target_date), 10)) AS wrong
