-- How far the work items of each project are.
SELECT COALESCE(jsonb_agg(line.answer ORDER BY line.project), '[]') AS lines FROM (
  SELECT p.id AS project, jsonb_build_object('project_id', p.id, 'project__name', p.name, 'cancelled_work_items', COUNT(*) FILTER (WHERE s.state_group = 'cancelled'), 'completed_work_items', COUNT(*) FILTER (WHERE s.state_group = 'completed'),
    'backlog_work_items', COUNT(*) FILTER (WHERE s.state_group = 'backlog'), 'un_started_work_items', COUNT(*) FILTER (WHERE s.state_group = 'unstarted'), 'started_work_items', COUNT(*) FILTER (WHERE s.state_group = 'started')) AS answer
  FROM counted_issues(:workspace::uuid, :user::uuid, :query::jsonb, NULL) i JOIN states s ON s.id = i.state_id JOIN projects p ON p.id = i.project_id GROUP BY p.id, p.name
) line
