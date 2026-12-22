SELECT p.id, p.name, p.identifier,
  COUNT(i.id) AS total_issues,
  COUNT(i.id) FILTER (WHERE s.state_group = 'completed') AS completed_issues,
  COUNT(i.id) FILTER (WHERE s.state_group = 'started') AS started_issues,
  COUNT(i.id) FILTER (WHERE s.state_group = 'unstarted') AS unstarted_issues,
  COUNT(i.id) FILTER (WHERE s.state_group = 'backlog') AS backlog_issues,
  COUNT(i.id) FILTER (WHERE s.state_group = 'cancelled') AS cancelled_issues,
  (SELECT COUNT(*) FROM cycles c WHERE c.project_id = p.id) AS total_cycles,
  (SELECT COUNT(*) FROM modules m WHERE m.project_id = p.id) AS total_modules
FROM projects p LEFT JOIN issues i ON i.project_id = p.id AND i.archived_at IS NULL AND NOT i.is_draft LEFT JOIN states s ON s.id = i.state_id
WHERE p.id = :project::uuid
GROUP BY p.id
