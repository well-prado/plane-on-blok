-- The project's cycles that share a day with the asked dates; none when a date is missing. The one being edited (`cycle_id`) does not count.
SELECT COUNT(*) = 0 AS status, COALESCE(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name)), '[]') AS conflicts
FROM cycles c
WHERE c.project_id = :project::uuid AND c.archived_at IS NULL AND c.id::text IS DISTINCT FROM lower(:body::jsonb ->> 'cycle_id')
  AND plane_day(c.start_date) <= plane_day(:body::jsonb ->> 'end_date') AND plane_day(c.end_date) >= plane_day(:body::jsonb ->> 'start_date')
