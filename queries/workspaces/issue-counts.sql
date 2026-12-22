SELECT COUNT(*) AS total_issues,
  COUNT(*) FILTER (WHERE s.state_group = 'completed') AS completed_issues,
  COUNT(*) FILTER (WHERE s.state_group = 'started') AS started_issues,
  COUNT(*) FILTER (WHERE s.state_group = 'backlog') AS backlog_issues
FROM issues i JOIN states s ON s.id = i.state_id
WHERE i.workspace_id = :workspace::uuid AND i.archived_at IS NULL AND NOT i.is_draft
