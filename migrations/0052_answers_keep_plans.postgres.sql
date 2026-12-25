-- The functions that write the app's answers, in PL/pgSQL. Postgres before 18 plans the body of a
-- LANGUAGE sql function it cannot inline again on every call, here once per comment, activity and item listed.
-- PL/pgSQL keeps the plans for the connection. The bodies are the ones they had: only the language changes.
-- use_column: a name that is both a column and a parameter reads the column, as in LANGUAGE sql.

CREATE OR REPLACE FUNCTION project_answer(p projects, member_role integer) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT jsonb_build_object(
    'id', p.id, 'name', p.name, 'identifier', p.identifier, 'description', p.description, 'workspace', p.workspace_id,
    'network', p.network, 'sort_order', p.sort_order, 'logo_props', p.logo_props, 'cover_image', p.cover_image, 'cover_image_url', p.cover_image,
    'cycle_view', p.cycle_view, 'module_view', p.module_view, 'issue_views_view', p.issue_views_view, 'page_view', p.page_view,
    'inbox_view', p.inbox_view, 'intake_view', p.inbox_view, 'guest_view_all_features', p.guest_view_all_features,
    'archive_in', p.archive_in, 'close_in', p.close_in, 'timezone', p.timezone, 'default_assignee', p.default_assignee,
    'member_role', member_role, 'is_favorite', FALSE, 'project_lead', p.project_lead, 'default_state', p.default_state
  ) || jsonb_build_object(
    'members', (SELECT COALESCE(jsonb_agg(m.user_id ORDER BY m.created_at), '[]') FROM project_members m WHERE m.project_id = p.id),
    'estimate', p.estimate_id, 'next_work_item_sequence', p.next_sequence_id,
    'anchor', (SELECT b.anchor FROM deploy_boards b WHERE b.project_id = p.id), -- set while published to /spaces
    'intake_count', (SELECT COUNT(*) FROM intake_issues i WHERE i.project_id = p.id AND i.status = -2),
    'archived_at', plane_time(p.archived_at), 'created_at', plane_time(p.created_at), 'updated_at', plane_time(p.updated_at),
    'created_by', p.created_by, 'updated_by', COALESCE(p.updated_by, p.created_by)
  )
  );
END $$;

CREATE OR REPLACE FUNCTION cycle_counts(cycle uuid) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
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
  );
END $$;

CREATE OR REPLACE FUNCTION module_counts(module uuid) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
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
  );
END $$;

CREATE OR REPLACE FUNCTION workspace_answer(w workspaces, member_role integer) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT jsonb_build_object(
    'id', w.id, 'slug', w.slug, 'name', w.name, 'role', member_role, 'owner', w.owner_id,
    'total_members', (SELECT COUNT(*) FROM workspace_members m WHERE m.workspace_id = w.id),
    'logo', w.logo_url, 'logo_url', w.logo_url, 'organization_size', w.organization_size, 'timezone', w.timezone,
    'background_color', w.background_color, 'created_by', w.owner_id, 'updated_by', w.owner_id,
    'created_at', plane_time(w.created_at), 'updated_at', plane_time(w.updated_at), 'deleted_at', NULL
  )
  );
END $$;

CREATE OR REPLACE FUNCTION issue_card(i issues) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT jsonb_build_object(
    'id', i.id, 'name', i.name, 'sequence_id', i.sequence_id, 'sort_order', i.sort_order, 'priority', COALESCE(NULLIF(i.priority, ''), 'none'),
    'description_html', COALESCE(NULLIF(i.description_html, ''), '<p></p>'), 'description_stripped', COALESCE(i.description_stripped, ''),
    'state_id', i.state_id, 'state', i.state_id, 'state__group', (SELECT s.state_group FROM states s WHERE s.id = i.state_id),
    'project_id', i.project_id, 'project', i.project_id, 'workspace_id', i.workspace_id, 'workspace', i.workspace_id,
    'parent_id', i.parent_id, 'parent', i.parent_id, 'cycle_id', (SELECT x.cycle_id FROM cycle_issues x WHERE x.issue_id = i.id LIMIT 1),
    'estimate_point', i.estimate_point, 'start_date', i.start_date, 'target_date', i.target_date, 'is_draft', i.is_draft
  ) || jsonb_build_object(
    'completed_at', plane_time(i.completed_at), 'archived_at', plane_time(i.archived_at),
    'created_at', plane_time(i.created_at), 'updated_at', plane_time(i.updated_at), 'created_by', i.created_by, 'updated_by', i.updated_by,
    'sub_issues_count', (SELECT COUNT(*) FROM issues x WHERE x.parent_id = i.id),
    'link_count', (SELECT COUNT(*) FROM issue_links x WHERE x.issue_id = i.id),
    'attachment_count', (SELECT COUNT(*) FROM issue_attachments x WHERE x.issue_id = i.id),
    'assignee_ids', (SELECT COALESCE(jsonb_agg(x.user_id), '[]') FROM issue_assignees x WHERE x.issue_id = i.id),
    'label_ids', (SELECT COALESCE(jsonb_agg(x.label_id), '[]') FROM issue_labels x WHERE x.issue_id = i.id),
    'module_ids', (SELECT COALESCE(jsonb_agg(x.module_id), '[]') FROM module_issues x WHERE x.issue_id = i.id)
  )
  );
END $$;

CREATE OR REPLACE FUNCTION row_answer(r jsonb) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT COALESCE(jsonb_object_agg(key, CASE
    WHEN key ~ '(_at|_till|_time)$' AND jsonb_typeof(value) = 'string' THEN to_jsonb(plane_time((value #>> '{}')::timestamptz))
    ELSE value END), '{}')
  FROM jsonb_each(r)
  );
END $$;

CREATE OR REPLACE FUNCTION comment_answer(c issue_comments) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT row_answer(to_jsonb(c)) || issue_place(c.issue_id) || jsonb_build_object('actor', c.actor_id, 'created_by', c.actor_id, 'updated_by', c.actor_id,
    'comment_json', '{}'::jsonb, 'attachments', '[]'::jsonb, 'parent', NULL, 'external_id', NULL, 'external_source', NULL,
    'is_member', EXISTS (SELECT 1 FROM project_members m WHERE m.project_id = c.project_id AND m.user_id = c.actor_id),
    'actor_detail', (SELECT user_answer(u) FROM users u WHERE u.id = c.actor_id),
    'comment_reactions', (SELECT COALESCE(jsonb_agg(comment_reaction_answer(r) ORDER BY r.created_at), '[]') FROM comment_reactions r WHERE r.comment_id = c.id))
  );
END $$;

CREATE OR REPLACE FUNCTION activity_answer(a issue_activities) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT issue_place(a.issue_id) || jsonb_build_object('id', a.id, 'verb', a.verb, 'field', CASE WHEN a.verb = 'created' AND a.field = 'issue' THEN NULL ELSE a.field END,
    'comment', a.comment, 'actor', a.actor_id, 'attachments', '[]'::jsonb, 'issue_comment', NULL, 'epoch', EXTRACT(EPOCH FROM a.created_at),
    'old_value', COALESCE(was.name, a.old_value), 'new_value', CASE WHEN a.verb = 'created' AND a.field = 'issue' THEN NULL ELSE COALESCE(now.name, a.new_value) END,
    'old_identifier', COALESCE(a.old_identifier, was.id), 'new_identifier', COALESCE(a.new_identifier, now.id),
    'created_at', plane_time(a.created_at), 'updated_at', plane_time(a.created_at),
    'actor_detail', (SELECT user_answer(u) FROM users u WHERE u.id = a.actor_id))
  FROM (SELECT) one
  LEFT JOIN states was ON a.field = 'state' AND was.id::text = a.old_value
  LEFT JOIN states now ON a.field = 'state' AND now.id::text = a.new_value
  );
END $$;

CREATE OR REPLACE FUNCTION project_for(p projects, person uuid, workspace_role integer) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT project_answer(p, CASE WHEN workspace_role = 20 THEN 20 ELSE m.role END) || jsonb_build_object('sort_order', COALESCE(m.sort_order, p.sort_order),
    'is_favorite', EXISTS (SELECT 1 FROM user_favorites f WHERE f.user_id = person AND f.entity_type = 'project' AND f.entity_identifier = p.id))
  FROM (SELECT) one LEFT JOIN project_members m ON m.project_id = p.id AND m.user_id = person
  );
END $$;

CREATE OR REPLACE FUNCTION issue_place(issue uuid) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT jsonb_build_object('issue', i.id, 'project', p.id, 'workspace', w.id,
    'issue_detail', jsonb_build_object('id', i.id, 'name', i.name, 'sequence_id', i.sequence_id, 'sort_order', i.sort_order, 'priority', i.priority,
      'start_date', i.start_date, 'target_date', i.target_date, 'description_html', i.description_html, 'description_json', '{}'::jsonb, 'is_draft', i.is_draft),
    'project_detail', jsonb_build_object('id', p.id, 'identifier', p.identifier, 'name', p.name, 'description', p.description, 'logo_props', p.logo_props,
      'cover_image', p.cover_image, 'cover_image_url', p.cover_image),
    'workspace_detail', jsonb_build_object('id', w.id, 'name', w.name, 'slug', w.slug, 'logo_url', w.logo_url))
  FROM issues i JOIN projects p ON p.id = i.project_id JOIN workspaces w ON w.id = i.workspace_id WHERE i.id = issue
  );
END $$;

CREATE OR REPLACE FUNCTION comment_reaction_answer(r comment_reactions) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT jsonb_build_object('id', r.id, 'comment', r.comment_id, 'actor', r.actor_id, 'reaction', r.reaction, 'display_name', u.display_name, 'project', c.project_id, 'workspace', c.workspace_id,
    'created_at', plane_time(r.created_at), 'updated_at', plane_time(r.created_at))
  FROM issue_comments c, users u WHERE c.id = r.comment_id AND u.id = r.actor_id
  );
END $$;

CREATE OR REPLACE FUNCTION link_answer(l issue_links) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT row_answer(to_jsonb(l)) || jsonb_build_object('issue', l.issue_id, 'project', l.project_id, 'workspace', l.workspace_id, 'updated_by', l.created_by,
    'created_by_detail', (SELECT user_answer(u) FROM users u WHERE u.id = l.created_by))
  );
END $$;

CREATE OR REPLACE FUNCTION reaction_answer(r issue_reactions) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT row_answer(to_jsonb(r)) || jsonb_build_object('issue', r.issue_id, 'project', i.project_id, 'workspace', i.workspace_id, 'actor', r.actor_id,
    'display_name', u.display_name, 'actor_detail', user_answer(u))
  FROM issues i, users u WHERE i.id = r.issue_id AND u.id = r.actor_id
  );
END $$;

CREATE OR REPLACE FUNCTION issue_detail(i issues, person uuid, expand text) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT issue_card(i) || jsonb_build_object('is_subscribed', EXISTS (SELECT 1 FROM issue_subscribers f WHERE f.issue_id = i.id AND f.user_id = person),
      'is_intake', EXISTS (SELECT 1 FROM intake_issues n WHERE n.issue_id = i.id AND n.status IN (-2, -1, 0)),
      'state_group', (SELECT s.state_group FROM states s WHERE s.id = i.state_id))
    || CASE WHEN strpos(expand, 'issue_reactions') > 0 THEN jsonb_build_object('issue_reactions',
      (SELECT COALESCE(jsonb_agg(reaction_answer(r) ORDER BY r.created_at), '[]') FROM issue_reactions r WHERE r.issue_id = i.id)) ELSE '{}' END
    || CASE WHEN strpos(expand, 'issue_link') > 0 THEN jsonb_build_object('issue_link',
      (SELECT COALESCE(jsonb_agg(link_answer(l) ORDER BY l.created_at DESC), '[]') FROM issue_links l WHERE l.issue_id = i.id)) ELSE '{}' END
    || CASE WHEN strpos(expand, 'issue_attachments') > 0 THEN jsonb_build_object('issue_attachments',
      (SELECT COALESCE(jsonb_agg(attachment_answer(a) ORDER BY a.created_at DESC), '[]') FROM issue_attachments a WHERE a.issue_id = i.id)) ELSE '{}' END
    || CASE WHEN strpos(expand, 'parent') > 0 THEN jsonb_build_object('parent', (SELECT issue_card(x) FROM issues x WHERE x.id = i.parent_id)) ELSE '{}' END
  );
END $$;

CREATE OR REPLACE FUNCTION activity_line(a issue_activities) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT activity_answer(a) || jsonb_build_object('project', a.project_id, 'workspace', a.workspace_id,
    'issue_detail', (SELECT jsonb_build_object('id', i.id, 'name', i.name, 'description_html', i.description_html, 'priority', i.priority,
      'start_date', i.start_date, 'target_date', i.target_date, 'sequence_id', i.sequence_id, 'sort_order', i.sort_order, 'is_draft', i.is_draft)
      FROM issues i WHERE i.id = a.issue_id),
    'project_detail', (SELECT project_brief(p) FROM projects p WHERE p.id = a.project_id),
    'workspace_detail', (SELECT workspace_brief(w) FROM workspaces w WHERE w.id = a.workspace_id))
  );
END $$;

CREATE OR REPLACE FUNCTION notification_answer(n notifications) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT row_answer(to_jsonb(n)) || jsonb_build_object('workspace', n.workspace_id, 'project', n.project_id, 'receiver', n.receiver_id,
    'triggered_by', n.sender_id, 'triggered_by_details', (SELECT person_brief(u) FROM users u WHERE u.id = n.sender_id),
    'is_mentioned_notification', n.sender LIKE '%mentioned%', 'is_inbox_issue', intake.pending, 'is_intake_issue', intake.pending,
    'message_html', '<p></p>', 'message_stripped', NULL, 'created_by', NULL, 'updated_by', NULL, 'deleted_at', NULL)
  FROM (SELECT EXISTS (SELECT 1 FROM intake_issues i WHERE i.issue_id = n.entity_identifier AND i.status IN (-2, 0, 2)) AS pending) intake
  );
END $$;

CREATE OR REPLACE FUNCTION webhook_change(field text, old_value jsonb, new_value jsonb, actor uuid, old_identifier uuid, new_identifier uuid) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT jsonb_build_object('field', field, 'old_value', old_value, 'new_value', new_value, 'old_identifier', old_identifier, 'new_identifier', new_identifier,
    'actor', (SELECT person_brief(u) || jsonb_build_object('email', u.email) FROM users u WHERE u.id = actor))
  );
END $$;

CREATE OR REPLACE FUNCTION is_favorite(viewer uuid, kind text, thing uuid) RETURNS boolean LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT EXISTS (SELECT 1 FROM user_favorites f WHERE f.user_id = viewer AND f.entity_type = kind AND f.entity_identifier = thing)
  );
END $$;

CREATE OR REPLACE FUNCTION uses_points(project uuid) RETURNS boolean LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT EXISTS (SELECT 1 FROM projects p JOIN estimates e ON e.id = p.estimate_id WHERE p.id = project AND e.type = 'points')
  );
END $$;

CREATE OR REPLACE FUNCTION cycle_items(cycle uuid) RETURNS uuid[] LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT COALESCE(array_agg(x.issue_id), '{}') FROM cycle_issues x WHERE x.cycle_id = cycle
  );
END $$;

CREATE OR REPLACE FUNCTION module_items(module uuid) RETURNS uuid[] LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT COALESCE(array_agg(x.issue_id), '{}') FROM module_issues x WHERE x.module_id = module
  );
END $$;

CREATE OR REPLACE FUNCTION work_progress(items uuid[]) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  WITH work AS (SELECT s.state_group AS grp, issue_points(i) AS points FROM counted_issues(items) i JOIN states s ON s.id = i.state_id)
  SELECT jsonb_build_object('total_issues', (SELECT COUNT(*) FROM work), 'total_estimate_points', (SELECT COALESCE(SUM(points), 0) FROM work))
    || jsonb_object_agg(g.name || '_issues', (SELECT COUNT(*) FROM work WHERE grp = g.name))
    || jsonb_object_agg(g.name || '_estimate_points', (SELECT COALESCE(SUM(points), 0) FROM work WHERE grp = g.name))
  FROM unnest(ARRAY['backlog', 'unstarted', 'started', 'completed', 'cancelled']) g (name)
  );
END $$;

CREATE OR REPLACE FUNCTION work_distribution(items uuid[], unit text, first_day date, last_day date) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  WITH work AS (
    SELECT i.id, (i.completed_at AT TIME ZONE 'UTC')::date AS done, CASE unit WHEN 'estimates' THEN COALESCE(issue_points(i), 0) ELSE 1 END AS size
    FROM counted_issues(items) i
  ), by_assignee AS (
    SELECT u.id, u.display_name, u.first_name, u.last_name, u.avatar, SUM(w.size) AS total, COALESCE(SUM(w.size) FILTER (WHERE w.done IS NOT NULL), 0) AS completed
    FROM work w LEFT JOIN issue_assignees a ON a.issue_id = w.id LEFT JOIN users u ON u.id = a.user_id GROUP BY u.id
  ), by_label AS (
    SELECT l.id, l.name, l.color, SUM(w.size) AS total, COALESCE(SUM(w.size) FILTER (WHERE w.done IS NOT NULL), 0) AS completed
    FROM work w LEFT JOIN issue_labels x ON x.issue_id = w.id LEFT JOIN labels l ON l.id = x.label_id GROUP BY l.id
  )
  SELECT jsonb_build_object(
    'assignees', (SELECT COALESCE(jsonb_agg(jsonb_build_object('assignee_id', id, 'display_name', display_name, 'first_name', first_name, 'last_name', last_name,
      'avatar_url', avatar, 'total_' || unit, total, 'completed_' || unit, completed, 'pending_' || unit, total - completed) ORDER BY display_name), '[]') FROM by_assignee),
    'labels', (SELECT COALESCE(jsonb_agg(jsonb_build_object('label_id', id, 'label_name', name, 'color', color,
      'total_' || unit, total, 'completed_' || unit, completed, 'pending_' || unit, total - completed) ORDER BY name), '[]') FROM by_label),
    'completion_chart', (SELECT COALESCE(jsonb_object_agg(d.day::date::text, CASE WHEN d.day::date <= today() THEN
        (SELECT COALESCE(SUM(size), 0) FROM work) - (SELECT COALESCE(SUM(size), 0) FROM work WHERE done <= d.day::date) END), '{}')
      FROM generate_series(first_day, LEAST(last_day, first_day + 3650), '1 day') d (day))
  )
  );
END $$;

CREATE OR REPLACE FUNCTION cycle_answer(c cycles, viewer uuid) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT row_answer(to_jsonb(c)) || work_progress(cycle_items(c.id)) || jsonb_build_object(
    'project', c.project_id, 'workspace', c.workspace_id, 'owned_by_id', c.owned_by, 'is_favorite', is_favorite(viewer, 'cycle', c.id),
    'assignee_ids', (SELECT COALESCE(jsonb_agg(DISTINCT a.user_id), '[]') FROM issue_assignees a WHERE a.issue_id = ANY (cycle_items(c.id))),
    'status', CASE
      WHEN c.start_date IS NULL OR c.end_date IS NULL THEN 'DRAFT'
      WHEN plane_day(c.start_date) > today() THEN 'UPCOMING'
      WHEN cycle_ended(c) THEN 'COMPLETED'
      ELSE 'CURRENT'
    END
  )
  );
END $$;

CREATE OR REPLACE FUNCTION module_answer(m modules, viewer uuid) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT row_answer(to_jsonb(m)) || work_progress(module_items(m.id)) || jsonb_build_object(
    'project', m.project_id, 'workspace', m.workspace_id, 'is_favorite', is_favorite(viewer, 'module', m.id),
    'member_ids', (SELECT COALESCE(jsonb_agg(x.user_id), '[]') FROM module_members x WHERE x.module_id = m.id)
  )
  );
END $$;

CREATE OR REPLACE FUNCTION module_link_answer(l module_links) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT row_answer(to_jsonb(l)) || jsonb_build_object('module', l.module_id, 'project', m.project_id, 'workspace', m.workspace_id)
  FROM modules m WHERE m.id = l.module_id
  );
END $$;

CREATE OR REPLACE FUNCTION sub_item_count(items uuid[]) RETURNS bigint LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT COUNT(*) FROM counted_issues(items) i WHERE i.parent_id IS NOT NULL
  );
END $$;

CREATE OR REPLACE FUNCTION page_answer(p pages, viewer uuid) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT jsonb_build_object(
    'id', p.id, 'name', p.name, 'color', p.color, 'access', p.access, 'is_locked', p.is_locked, 'owned_by', p.owned_by, 'parent', p.parent_id,
    'logo_props', p.logo_props, 'view_props', p.view_props, 'is_favorite', is_favorite(viewer, 'page', p.id),
    'project_id', p.project_id, 'project_ids', jsonb_build_array(p.project_id), 'workspace', p.workspace_id, 'workspace_id', p.workspace_id,
    'label_ids', (SELECT COALESCE(jsonb_agg(l.label_id), '[]') FROM page_labels l WHERE l.page_id = p.id),
    'created_by', p.created_by, 'updated_by', COALESCE(p.updated_by, p.created_by),
    'archived_at', plane_time(p.archived_at), 'created_at', plane_time(p.created_at), 'updated_at', plane_time(p.updated_at)
  )
  );
END $$;

CREATE OR REPLACE FUNCTION favorite_answer(f user_favorites) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
#variable_conflict use_column
BEGIN
  RETURN (
  SELECT row_answer(to_jsonb(f)) || jsonb_build_object('parent', f.parent_id, 'entity_data', (
    SELECT jsonb_build_object('id', t.id, 'name', t.name, 'logo_props', t.logo_props, 'project_id', t.project_id)
    FROM favorite_target(f.entity_type, f.entity_identifier::text, f.user_id) t))
  );
END $$;
