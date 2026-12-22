-- A workspace's work items, or one project's, by how far they are.
SELECT COUNT(*) AS total,
  COUNT(*) FILTER (WHERE s.state_group = 'completed') AS completed,
  COUNT(*) FILTER (WHERE s.state_group = 'started') AS started,
  COUNT(*) FILTER (WHERE s.state_group = 'backlog') AS backlog,
  COALESCE(:x_axis::text, 'state_id') AS x_axis, COALESCE(:y_axis::text, 'issue_count') AS y_axis, COALESCE(:format::text, 'csv') AS format
FROM issues i JOIN states s ON s.id = i.state_id
WHERE i.workspace_id = :workspace::uuid AND (:project::text IS NULL OR i.project_id::text = :project) AND i.archived_at IS NULL AND NOT i.is_draft
