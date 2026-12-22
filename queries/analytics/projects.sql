SELECT p.id, p.name, p.identifier, COUNT(i.id) AS total_issues, COUNT(i.id) FILTER (WHERE s.state_group = 'completed') AS completed_issues
FROM projects p LEFT JOIN issues i ON i.project_id = p.id AND i.archived_at IS NULL AND NOT i.is_draft LEFT JOIN states s ON s.id = i.state_id
WHERE p.workspace_id = :workspace::uuid
GROUP BY p.id, p.name, p.identifier ORDER BY p.name
