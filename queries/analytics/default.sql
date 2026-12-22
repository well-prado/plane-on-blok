-- A summary of a workspace's work items: how far, whose, and what was done in each month of this year.
WITH i AS (SELECT i.*, s.state_group FROM counted_issues(:workspace::uuid, :user::uuid, COALESCE(:query::jsonb, '{}'), NULL) i JOIN states s ON s.id = i.state_id),
groups AS (SELECT state_group, COUNT(*) AS size FROM i GROUP BY 1),
people AS (SELECT i.id, i.completed_at, u.first_name, u.last_name, u.display_name, u.id AS person, u.avatar FROM i LEFT JOIN issue_assignees a ON a.issue_id = i.id LEFT JOIN users u ON u.id = a.user_id)
SELECT jsonb_build_object('total_issues', (SELECT COUNT(*) FROM i), 'open_issues', (SELECT COUNT(*) FROM i WHERE state_group IN ('backlog', 'unstarted', 'started')),
  'total_issues_classified', (SELECT COALESCE(jsonb_agg(jsonb_build_object('state_group', state_group, 'state_count', size) ORDER BY state_group), '[]') FROM groups),
  'open_issues_classified', (SELECT COALESCE(jsonb_agg(jsonb_build_object('state_group', state_group, 'state_count', size) ORDER BY state_group), '[]') FROM groups WHERE state_group IN ('backlog', 'unstarted', 'started')),
  'issue_completed_month_wise', (SELECT COALESCE(jsonb_agg(jsonb_build_object('month', m.month, 'count', m.size) ORDER BY m.month), '[]')
    FROM (SELECT EXTRACT(MONTH FROM completed_at)::int AS month, COUNT(*) AS size FROM i WHERE EXTRACT(YEAR FROM completed_at) = EXTRACT(YEAR FROM NOW()) GROUP BY 1) m),
  'most_issue_created_user', (SELECT COALESCE(jsonb_agg(jsonb_build_object('created_by__first_name', u.first_name, 'created_by__last_name', u.last_name, 'created_by__display_name', u.display_name,
      'created_by__id', u.id, 'created_by__avatar_url', u.avatar, 'count', t.size) ORDER BY t.size DESC), '[]')
    FROM (SELECT created_by, COUNT(*) AS size FROM i WHERE created_by IS NOT NULL GROUP BY 1 ORDER BY 2 DESC LIMIT 5) t JOIN users u ON u.id = t.created_by),
  'most_issue_closed_user', (SELECT COALESCE(jsonb_agg(jsonb_build_object('assignees__first_name', t.first_name, 'assignees__last_name', t.last_name, 'assignees__display_name', t.display_name,
      'assignees__id', t.person, 'assignees__avatar_url', t.avatar, 'count', t.size) ORDER BY t.size DESC), '[]')
    FROM (SELECT first_name, last_name, display_name, person, avatar, COUNT(*) AS size FROM people WHERE completed_at IS NOT NULL AND person IS NOT NULL GROUP BY 1, 2, 3, 4, 5 ORDER BY 6 DESC LIMIT 5) t),
  'pending_issue_user', (SELECT COALESCE(jsonb_agg(jsonb_build_object('assignees__first_name', t.first_name, 'assignees__last_name', t.last_name, 'assignees__display_name', t.display_name,
      'assignees__id', t.person, 'assignees__avatar_url', t.avatar, 'count', t.size) ORDER BY t.size DESC), '[]')
    FROM (SELECT first_name, last_name, display_name, person, avatar, COUNT(*) AS size FROM people WHERE completed_at IS NULL GROUP BY 1, 2, 3, 4, 5) t),
  'open_estimate_sum', NULL, 'total_estimate_sum', NULL) AS summary
