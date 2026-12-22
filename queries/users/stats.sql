-- What a person has to do and has done, in the projects the caller may read.
WITH open AS (
  SELECT i.*, s.state_group FROM issues i JOIN states s ON s.id = i.state_id
  WHERE i.workspace_id = :workspace::uuid AND i.archived_at IS NULL AND NOT i.is_draft AND s.state_group <> 'triage'
    AND i.project_id IN (SELECT open_projects(:workspace::uuid, :user::uuid))
), assigned AS (
  SELECT o.* FROM open o JOIN issue_assignees a ON a.issue_id = o.id WHERE a.user_id::text = lower(:person)
), cycle AS (
  SELECT DISTINCT c.id, c.name, c.project_id, c.start_date > to_char(NOW(), 'YYYY-MM-DD') AS ahead,
    c.start_date <= to_char(NOW(), 'YYYY-MM-DD') AND left(c.end_date, 10) >= to_char(NOW(), 'YYYY-MM-DD') AS now
  FROM cycles c JOIN cycle_issues x ON x.cycle_id = c.id JOIN assigned a ON a.id = x.issue_id
)
SELECT jsonb_build_object(
  'state_distribution', (SELECT COALESCE(jsonb_agg(jsonb_build_object('state_group', g.state_group, 'state_count', g.n) ORDER BY g.state_group), '[]')
    FROM (SELECT state_group, COUNT(*) AS n FROM assigned GROUP BY 1) g),
  'priority_distribution', (SELECT COALESCE(jsonb_agg(jsonb_build_object('priority', g.priority, 'priority_count', g.n, 'priority_order', g.place) ORDER BY g.place), '[]')
    FROM (SELECT priority, COUNT(*) AS n, array_position(ARRAY['urgent', 'high', 'medium', 'low', 'none'], priority) - 1 AS place FROM assigned GROUP BY 1) g),
  'created_issues', (SELECT COUNT(*) FROM open WHERE created_by::text = lower(:person)),
  'assigned_issues', (SELECT COUNT(*) FROM assigned),
  'pending_issues', (SELECT COUNT(*) FROM assigned WHERE state_group NOT IN ('completed', 'cancelled')),
  'completed_issues', (SELECT COUNT(*) FROM assigned WHERE state_group = 'completed'),
  'subscribed_issues', (SELECT COUNT(*) FROM open o JOIN issue_subscribers s ON s.issue_id = o.id WHERE s.user_id::text = lower(:person)),
  'present_cycles', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cycle__name', name, 'cycle__id', id, 'cycle__project_id', project_id)), '[]') FROM cycle WHERE now),
  'upcoming_cycles', (SELECT COALESCE(jsonb_agg(jsonb_build_object('cycle__name', name, 'cycle__id', id, 'cycle__project_id', project_id)), '[]') FROM cycle WHERE ahead)
) AS stats
