SELECT COALESCE(jsonb_agg(issue_row(i) ORDER BY i.archived_at DESC), '[]') AS issues
FROM issues i
WHERE i.id IN (SELECT x.id FROM issues x WHERE x.project_id = :project::uuid AND x.archived_at IS NOT NULL ORDER BY x.archived_at DESC LIMIT 100)
