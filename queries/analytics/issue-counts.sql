-- A workspace's work items, or one project's, by how far they are.
SELECT COUNT(*) AS total, COUNT(*) FILTER (WHERE s.state_group = 'completed') AS completed, COUNT(*) FILTER (WHERE s.state_group = 'started') AS started,
  COUNT(*) FILTER (WHERE s.state_group = 'backlog') AS backlog, COALESCE(:format::text, 'csv') AS format
FROM counted_issues(:workspace::uuid, :user::uuid, '{}', :project::uuid) i JOIN states s ON s.id = i.state_id
