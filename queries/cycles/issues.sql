SELECT COALESCE(jsonb_agg(issue_row(i) ORDER BY i.sort_order, i.created_at), '[]') AS issues, COUNT(*) AS total
FROM cycle_issues x JOIN issues i ON i.id = x.issue_id
WHERE x.cycle_id::text = lower(:cycle) AND i.project_id = :project::uuid
