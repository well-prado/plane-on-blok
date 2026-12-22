-- The shapes Plane's web app reads for a project and what belongs to it, each written once, so a
-- route is a query (queries/projects) instead of a handler that formats rows.

-- `2026-12-17T12:34:56.789Z`, as Plane's clients read a time.
CREATE FUNCTION plane_time(t TIMESTAMPTZ) RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
  SELECT to_char(t AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"')
$$;

-- How a member sees a project's work items until they change it.
CREATE FUNCTION default_view_props() RETURNS JSONB LANGUAGE sql IMMUTABLE AS $$
  SELECT '{
    "filters": {"state": null, "labels": null, "priority": null, "assignees": null, "created_by": null,
      "start_date": null, "subscriber": null, "state_group": null, "target_date": null},
    "display_filters": {"type": null, "layout": "kanban", "group_by": "state", "order_by": "-created_at",
      "sub_issue": true, "show_empty_groups": true, "calendar_date_range": ""},
    "display_properties": {"key": true, "link": true, "state": true, "labels": true, "assignee": true,
      "due_date": true, "estimate": true, "priority": true, "created_on": true, "start_date": true,
      "updated_on": true, "sub_issue_count": true, "attachment_count": true}
  }'::jsonb
$$;

CREATE FUNCTION user_answer(u users) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'id', u.id, 'email', u.email, 'username', u.username, 'first_name', u.first_name, 'last_name', u.last_name,
    'display_name', COALESCE(NULLIF(u.display_name, ''), split_part(u.email, '@', 1)),
    'avatar', u.avatar, 'avatar_url', NULL, 'cover_image', NULL, 'cover_image_url', NULL,
    'is_active', u.is_active, 'is_bot', u.is_bot, 'is_email_verified', u.is_email_verified, 'is_password_autoset', FALSE,
    'user_timezone', u.user_timezone, 'date_joined', plane_time(u.date_joined),
    'last_login_medium', u.last_login_medium, 'last_login_time', plane_time(u.last_login_time)
  )
$$;

CREATE FUNCTION project_answer(p projects, member_role INT) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'id', p.id, 'name', p.name, 'identifier', p.identifier, 'description', p.description, 'workspace', p.workspace_id,
    'network', p.network, 'sort_order', p.sort_order, 'logo_props', p.logo_props, 'cover_image', NULL, 'cover_image_url', NULL,
    'cycle_view', p.cycle_view, 'module_view', p.module_view, 'issue_views_view', p.issue_views_view,
    'page_view', p.page_view, 'inbox_view', p.inbox_view, 'guest_view_all_features', FALSE,
    'member_role', member_role, 'is_favorite', FALSE, 'project_lead', p.project_lead, 'default_state', p.default_state,
    'estimate', p.estimate_id, 'next_work_item_sequence', p.next_sequence_id,
    'anchor', (SELECT b.anchor FROM deploy_boards b WHERE b.project_id = p.id), -- set while published to /spaces
    'intake_count', (SELECT COUNT(*) FROM intake_issues i WHERE i.project_id = p.id AND i.status = -2),
    'archived_at', plane_time(p.archived_at), 'created_at', plane_time(p.created_at), 'updated_at', plane_time(p.updated_at),
    'created_by', p.created_by, 'updated_by', p.created_by
  )
$$;

CREATE FUNCTION state_answer(s states) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'id', s.id, 'project_id', s.project_id, 'workspace_id', s.workspace_id, 'name', s.name, 'color', s.color,
    'description', s.description, 'group', s.state_group, 'default', s.is_default, 'sequence', s.sequence,
    'created_at', plane_time(s.created_at), 'updated_at', plane_time(s.updated_at)
  )
$$;

CREATE FUNCTION label_answer(l labels) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'id', l.id, 'project_id', l.project_id, 'workspace_id', l.workspace_id, 'name', l.name, 'color', l.color,
    'description', l.description, 'parent_id', l.parent_id, 'sort_order', l.sort_order,
    'created_at', plane_time(l.created_at), 'updated_at', plane_time(l.updated_at)
  )
$$;

CREATE FUNCTION estimate_answer(e estimates) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'id', e.id, 'project_id', e.project_id, 'workspace_id', e.workspace_id, 'name', e.name, 'description', e.description,
    'type', e.type, 'points', e.points, 'created_at', plane_time(e.created_at)
  )
$$;

-- How one member sees the project's work items; a part they never set falls back to the default.
CREATE FUNCTION project_view_answer(m project_members) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT default_view_props() || m.view_props || jsonb_build_object(
    'id', m.id, 'project', m.project_id, 'workspace', m.workspace_id, 'user', m.user_id, 'rich_filters', '{}'::jsonb,
    'created_at', plane_time(m.created_at), 'updated_at', plane_time(m.updated_at), 'deleted_at', NULL
  )
$$;
