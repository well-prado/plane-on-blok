-- Of the work items asked for, how many the project has and how many are neither done nor cancelled:
-- only those can be archived.
SELECT COUNT(*) AS found, COUNT(*) FILTER (WHERE s.state_group NOT IN ('completed', 'cancelled')) AS open, to_char(NOW(), 'YYYY-MM-DD') AS today
FROM issues i JOIN states s ON s.id = i.state_id
WHERE i.project_id = :project::uuid AND NOT i.is_draft AND (i.id::text = lower(:issue::text) OR COALESCE(:body::jsonb -> 'issue_ids', '[]') ? i.id::text)
