-- `type` of the address: projects (how many of each thing), custom-work-items (by any axis) or work-items (over time).
SELECT CASE COALESCE(:query::jsonb ->> 'type', 'projects')
  WHEN 'custom-work-items' THEN custom_chart(:workspace::uuid, :user::uuid, :query::jsonb, :project::uuid)
  WHEN 'work-items' THEN progress_chart(:workspace::uuid, :user::uuid, :query::jsonb, :project::uuid)
  ELSE (
    WITH p AS (SELECT id FROM counted_projects(:workspace::uuid, :user::uuid, :query::jsonb ->> 'project_ids', :project::uuid)), day AS (SELECT :query::jsonb ->> 'date_filter' AS asked)
    SELECT jsonb_agg(jsonb_build_object('key', k.key, 'name', k.name, 'count', k.size) ORDER BY k.place) FROM day d, LATERAL (VALUES
      (1, 'work_items', 'Work Items', (SELECT COUNT(*) FROM counted_issues(:workspace::uuid, :user::uuid, :query::jsonb, :project::uuid) i WHERE in_asked_days(i.created_at, d.asked))),
      (2, 'cycles', 'Cycles', (SELECT COUNT(*) FROM cycles x JOIN p ON p.id = x.project_id WHERE in_asked_days(x.created_at, d.asked))),
      (3, 'modules', 'Modules', (SELECT COUNT(*) FROM modules x JOIN p ON p.id = x.project_id WHERE in_asked_days(x.created_at, d.asked))),
      (4, 'intake', 'Intake', (SELECT COUNT(*) FROM intake_issues x JOIN p ON p.id = x.project_id WHERE in_asked_days(x.created_at, d.asked))),
      (5, 'members', 'Members', (SELECT COUNT(*) FROM workspace_members x WHERE x.workspace_id = :workspace::uuid AND in_asked_days(x.created_at, d.asked))),
      (6, 'pages', 'Pages', (SELECT COUNT(*) FROM pages x JOIN p ON p.id = x.project_id WHERE in_asked_days(x.created_at, d.asked))),
      (7, 'views', 'Views', (SELECT COUNT(*) FROM issue_views x JOIN p ON p.id = x.project_id WHERE in_asked_days(x.created_at, d.asked)))
    ) k (place, key, name, size)
  ) END AS chart
