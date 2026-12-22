-- How far the work items of each person in a project are; with no name, the ones nobody has.
SELECT COALESCE(jsonb_agg(line.answer ORDER BY line.name NULLS LAST), '[]') AS lines FROM (
  SELECT u.display_name AS name, jsonb_build_object('display_name', u.display_name, 'assignee_id', u.id, 'avatar_url', u.avatar, 'cancelled_work_items', COUNT(*) FILTER (WHERE s.state_group = 'cancelled'),
    'completed_work_items', COUNT(*) FILTER (WHERE s.state_group = 'completed'), 'backlog_work_items', COUNT(*) FILTER (WHERE s.state_group = 'backlog'),
    'un_started_work_items', COUNT(*) FILTER (WHERE s.state_group = 'unstarted'), 'started_work_items', COUNT(*) FILTER (WHERE s.state_group = 'started')) AS answer
  FROM counted_issues(:workspace::uuid, :user::uuid, :query::jsonb, :project::uuid) i JOIN states s ON s.id = i.state_id LEFT JOIN issue_assignees a ON a.issue_id = i.id LEFT JOIN users u ON u.id = a.user_id
  GROUP BY u.id
) line
