-- The project's cycles that share a day with the asked dates (ISO text); none when a date is missing.
SELECT COUNT(*) = 0 AS status, COALESCE(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name)), '[]') AS conflicts
FROM cycles c
WHERE c.project_id = :project::uuid AND c.archived_at IS NULL
  AND c.start_date <= NULLIF(:body::jsonb ->> 'end_date', '') AND c.end_date >= NULLIF(:body::jsonb ->> 'start_date', '')
