-- The numbers on top of the analytics page: of its first tab, or of the work items' one.
WITH p AS (SELECT * FROM counted_projects(:workspace::uuid, :user::uuid, :query::jsonb ->> 'project_ids', :project::uuid)),
i AS (SELECT s.state_group FROM counted_issues(:workspace::uuid, :user::uuid, :query::jsonb, :project::uuid) i JOIN states s ON s.id = i.state_id WHERE in_asked_days(i.created_at, :query::jsonb ->> 'date_filter')),
m AS (SELECT x.role FROM workspace_members x WHERE COALESCE(:query::jsonb ->> 'project_ids', '') = '' AND x.workspace_id = :workspace::uuid AND in_asked_days(x.created_at, :query::jsonb ->> 'date_filter')
  UNION ALL SELECT x.role FROM project_members x WHERE COALESCE(:query::jsonb ->> 'project_ids', '') <> '' AND x.project_id IN (SELECT id FROM p) AND in_asked_days(x.created_at, :query::jsonb ->> 'date_filter'))
SELECT CASE WHEN :project::text IS NOT NULL OR :query::jsonb ->> 'tab' = 'work-items' THEN (
  SELECT jsonb_build_object('total_work_items', jsonb_build_object('count', COUNT(*)), 'started_work_items', jsonb_build_object('count', COUNT(*) FILTER (WHERE i.state_group = 'started')),
    'backlog_work_items', jsonb_build_object('count', COUNT(*) FILTER (WHERE i.state_group = 'backlog')), 'un_started_work_items', jsonb_build_object('count', COUNT(*) FILTER (WHERE i.state_group = 'unstarted')),
    'completed_work_items', jsonb_build_object('count', COUNT(*) FILTER (WHERE i.state_group = 'completed'))) FROM i
) ELSE jsonb_build_object(
  'total_users', jsonb_build_object('count', (SELECT COUNT(*) FROM m)), 'total_admins', jsonb_build_object('count', (SELECT COUNT(*) FROM m WHERE role = 20)),
  'total_members', jsonb_build_object('count', (SELECT COUNT(*) FROM m WHERE role = 15)), 'total_guests', jsonb_build_object('count', (SELECT COUNT(*) FROM m WHERE role = 5)),
  'total_projects', jsonb_build_object('count', (SELECT COUNT(*) FROM p WHERE in_asked_days(p.created_at, :query::jsonb ->> 'date_filter'))), 'total_work_items', jsonb_build_object('count', (SELECT COUNT(*) FROM i)),
  'total_cycles', jsonb_build_object('count', (SELECT COUNT(*) FROM cycles c JOIN p ON p.id = c.project_id WHERE in_asked_days(c.created_at, :query::jsonb ->> 'date_filter'))),
  'total_intake', jsonb_build_object('count', (SELECT COUNT(*) FROM intake_issues n JOIN p ON p.id = n.project_id WHERE in_asked_days(n.created_at, :query::jsonb ->> 'date_filter')))
) END AS counts
