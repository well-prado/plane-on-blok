-- Always one row: why a new module (no `module`), or an edit of one, cannot be saved, or null.
SELECT CASE
  WHEN m.archived_at IS NOT NULL THEN 'Archived module cannot be updated'
  WHEN edited_day(:body::jsonb, 'start_date', m.start_date) > edited_day(:body::jsonb, 'target_date', m.target_date) THEN 'Start date cannot exceed target date'
  WHEN EXISTS (SELECT 1 FROM modules x WHERE x.project_id = :project::uuid AND x.name = :body::jsonb ->> 'name' AND x.id IS DISTINCT FROM m.id) THEN 'Module with this name already exists'
END AS problem
FROM (SELECT) one LEFT JOIN modules m ON m.id::text = lower(:module::text) AND m.project_id = :project::uuid
