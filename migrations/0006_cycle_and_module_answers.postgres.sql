-- Cycles, modules and their work items, as Plane's web app reads them.

-- A work item's own columns, with its times as Plane's clients read them.
CREATE FUNCTION issue_row(i issues) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT to_jsonb(i) || jsonb_build_object(
    'completed_at', plane_time(i.completed_at), 'archived_at', plane_time(i.archived_at),
    'created_at', plane_time(i.created_at), 'updated_at', plane_time(i.updated_at),
    'state_group', (SELECT s.state_group FROM states s WHERE s.id = i.state_id)
  )
$$;

CREATE FUNCTION cycle_counts(cycle UUID) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'total_issues', COUNT(*),
    'completed_issues', COUNT(*) FILTER (WHERE s.state_group = 'completed'),
    'started_issues', COUNT(*) FILTER (WHERE s.state_group = 'started'),
    'unstarted_issues', COUNT(*) FILTER (WHERE s.state_group = 'unstarted'),
    'backlog_issues', COUNT(*) FILTER (WHERE s.state_group = 'backlog'),
    'cancelled_issues', COUNT(*) FILTER (WHERE s.state_group = 'cancelled')
  )
  FROM cycle_issues x JOIN issues i ON i.id = x.issue_id JOIN states s ON s.id = i.state_id
  WHERE x.cycle_id = cycle
$$;

CREATE FUNCTION module_counts(module UUID) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'total_issues', COUNT(*),
    'completed_issues', COUNT(*) FILTER (WHERE s.state_group = 'completed'),
    'started_issues', COUNT(*) FILTER (WHERE s.state_group = 'started'),
    'unstarted_issues', COUNT(*) FILTER (WHERE s.state_group = 'unstarted'),
    'backlog_issues', COUNT(*) FILTER (WHERE s.state_group = 'backlog'),
    'cancelled_issues', COUNT(*) FILTER (WHERE s.state_group = 'cancelled')
  )
  FROM module_issues x JOIN issues i ON i.id = x.issue_id JOIN states s ON s.id = i.state_id
  WHERE x.module_id = module
$$;

-- A cycle without both dates is a draft; its dates are ISO text, so comparing them as text is enough.
CREATE FUNCTION cycle_answer(c cycles) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT to_jsonb(c) || cycle_counts(c.id) || jsonb_build_object(
    'project', c.project_id, 'workspace', c.workspace_id, 'is_favorite', FALSE,
    'status', CASE
      WHEN c.start_date IS NULL OR c.end_date IS NULL THEN 'draft'
      WHEN left(c.start_date, 10) > to_char(NOW(), 'YYYY-MM-DD') THEN 'upcoming'
      WHEN left(c.end_date, 10) < to_char(NOW(), 'YYYY-MM-DD') THEN 'completed'
      ELSE 'current'
    END,
    'archived_at', plane_time(c.archived_at), 'created_at', plane_time(c.created_at), 'updated_at', plane_time(c.updated_at)
  )
$$;

CREATE FUNCTION module_answer(m modules) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT to_jsonb(m) || module_counts(m.id) || jsonb_build_object(
    'project', m.project_id, 'workspace', m.workspace_id, 'is_favorite', FALSE, 'member_ids', '[]'::jsonb,
    'archived_at', plane_time(m.archived_at), 'created_at', plane_time(m.created_at), 'updated_at', plane_time(m.updated_at)
  )
$$;
