-- The six states Plane gives a new project.
INSERT INTO states (id, project_id, workspace_id, name, color, state_group, is_default, sequence)
SELECT CASE WHEN s.state_group = 'backlog' THEN p.default_state ELSE gen_random_uuid() END,
  p.id, p.workspace_id, s.name, s.color, s.state_group, s.state_group = 'backlog', s.sequence
FROM projects p, (VALUES
  ('Backlog', '#60646C', 'backlog', 15000),
  ('Todo', '#60646C', 'unstarted', 25000),
  ('In Progress', '#F59E0B', 'started', 35000),
  ('Done', '#46A758', 'completed', 45000),
  ('Cancelled', '#9AA4BC', 'cancelled', 55000),
  ('Triage', '#4E5355', 'triage', 65000)
) AS s (name, color, state_group, sequence)
WHERE p.id = :project::uuid
