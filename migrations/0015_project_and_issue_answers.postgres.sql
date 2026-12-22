-- What a project, a work item, its comments and its history answer, whole as Plane's web app reads
-- them, and the settings that were asked for but never kept.

ALTER TABLE projects ADD COLUMN archive_in INT NOT NULL DEFAULT 0, ADD COLUMN close_in INT NOT NULL DEFAULT 0,
  ADD COLUMN timezone TEXT NOT NULL DEFAULT 'UTC', ADD COLUMN default_assignee UUID REFERENCES users(id) ON DELETE SET NULL,
  ADD COLUMN updated_by UUID;
ALTER TABLE project_members ADD COLUMN preferences JSONB NOT NULL DEFAULT '{}';
ALTER TABLE issue_comments ADD COLUMN edited_at TIMESTAMPTZ;
ALTER TABLE issue_links ADD COLUMN metadata JSONB NOT NULL DEFAULT '{}';
-- The cycle and modules a draft asks for; it joins them when it becomes a work item.
ALTER TABLE issues ADD COLUMN draft_links JSONB NOT NULL DEFAULT '{}';

-- The first state of a project was kept as its `default_state` too. Plane means another thing by it,
-- the state work items are closed to; where new ones start is the state marked `is_default`.
UPDATE projects p SET default_state = NULL FROM states s WHERE s.id = p.default_state AND s.state_group NOT IN ('completed', 'cancelled');

CREATE OR REPLACE FUNCTION default_view_props() RETURNS JSONB LANGUAGE sql IMMUTABLE AS $$
  SELECT '{
    "filters": {"state": null, "labels": null, "priority": null, "assignees": null, "created_by": null,
      "start_date": null, "subscriber": null, "state_group": null, "target_date": null},
    "display_filters": {"type": null, "layout": "list", "group_by": null, "order_by": "-created_at",
      "sub_issue": true, "show_empty_groups": true, "calendar_date_range": ""},
    "display_properties": {"key": true, "link": true, "state": true, "labels": true, "assignee": true,
      "due_date": true, "estimate": true, "priority": true, "created_on": true, "start_date": true,
      "updated_on": true, "sub_issue_count": true, "attachment_count": true}
  }'::jsonb
$$;

-- An edit of how someone sees work items. Its new filters (`rich_filters`) are replaced whole.
CREATE OR REPLACE FUNCTION merge_view_props(props JSONB, edit JSONB) RETURNS JSONB LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object(
    'filters', now.props -> 'filters' || COALESCE(NULLIF(edit -> 'filters', 'null'), '{}'),
    'display_filters', now.props -> 'display_filters' || COALESCE(NULLIF(edit -> 'display_filters', 'null'), '{}'),
    'display_properties', now.props -> 'display_properties' || COALESCE(NULLIF(edit -> 'display_properties', 'null'), '{}'),
    'rich_filters', COALESCE(NULLIF(edit -> 'rich_filters', 'null'), now.props -> 'rich_filters', '{}')
  )
  FROM (SELECT default_view_props() || props AS props) now
$$;

CREATE FUNCTION project_preferences(m project_members) RETURNS JSONB LANGUAGE sql IMMUTABLE AS $$
  SELECT '{"pages": {"block_display": true}, "navigation": {"default_tab": "work_items", "hide_in_more_menu": []}}'::jsonb || m.preferences
$$;

CREATE OR REPLACE FUNCTION project_view_answer(m project_members) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT default_view_props() || '{"rich_filters": {}}' || m.view_props || jsonb_build_object(
    'id', m.id, 'project', m.project_id, 'workspace', m.workspace_id, 'user', m.user_id, 'preferences', project_preferences(m), 'sort_order', m.sort_order,
    'created_at', plane_time(m.created_at), 'updated_at', plane_time(m.updated_at), 'deleted_at', NULL
  )
$$;

CREATE OR REPLACE FUNCTION project_answer(p projects, member_role INT) RETURNS JSONB LANGUAGE sql STABLE AS $$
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
$$;

-- A project as one person has it: their role, their place for it and whether it is a favorite. An admin
-- of the workspace has every project; anyone else outside it has no role, and is offered to join.
CREATE FUNCTION project_for(p projects, person UUID, workspace_role INT) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT project_answer(p, CASE WHEN workspace_role = 20 THEN 20 ELSE m.role END) || jsonb_build_object('sort_order', COALESCE(m.sort_order, p.sort_order),
    'is_favorite', EXISTS (SELECT 1 FROM user_favorites f WHERE f.user_id = person AND f.entity_type = 'project' AND f.entity_identifier = p.id))
  FROM (SELECT) one LEFT JOIN project_members m ON m.project_id = p.id AND m.user_id = person
$$;

-- `order` is the state's place among those of its group, from above 0 to 1.
CREATE OR REPLACE FUNCTION state_answer(s states) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'id', s.id, 'project_id', s.project_id, 'workspace_id', s.workspace_id, 'name', s.name, 'color', s.color,
    'description', s.description, 'group', s.state_group, 'default', s.is_default, 'sequence', s.sequence,
    'order', (SELECT ROUND(COUNT(*) FILTER (WHERE x.sequence < s.sequence OR x.id = s.id)::numeric / GREATEST(COUNT(*), 1), 4)
      FROM states x WHERE x.project_id = s.project_id AND x.state_group = s.state_group),
    'created_at', plane_time(s.created_at), 'updated_at', plane_time(s.updated_at)
  )
$$;

CREATE OR REPLACE FUNCTION label_answer(l labels) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'id', l.id, 'project_id', l.project_id, 'workspace_id', l.workspace_id, 'name', l.name, 'color', l.color,
    'description', l.description, 'parent', l.parent_id, 'parent_id', l.parent_id, 'sort_order', l.sort_order,
    'created_at', plane_time(l.created_at), 'updated_at', plane_time(l.updated_at)
  )
$$;

CREATE OR REPLACE FUNCTION intake_answer(n intake_issues) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT row_answer(to_jsonb(n)) || jsonb_build_object('issue', issue_card(i), 'issue_detail', issue_card(i),
    'duplicate_issue_detail', (SELECT jsonb_build_object('id', d.id, 'name', d.name, 'sequence_id', d.sequence_id, 'project_id', d.project_id, 'priority', d.priority)
      FROM issues d WHERE d.id = n.duplicate_to))
  FROM issues i WHERE i.id = n.issue_id
$$;

-- What stands beside a comment, a reaction or a line of history: the work item, its project and workspace.
CREATE FUNCTION issue_place(issue UUID) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('issue', i.id, 'project', p.id, 'workspace', w.id,
    'issue_detail', jsonb_build_object('id', i.id, 'name', i.name, 'sequence_id', i.sequence_id, 'sort_order', i.sort_order, 'priority', i.priority,
      'start_date', i.start_date, 'target_date', i.target_date, 'description_html', i.description_html, 'description_json', '{}'::jsonb, 'is_draft', i.is_draft),
    'project_detail', jsonb_build_object('id', p.id, 'identifier', p.identifier, 'name', p.name, 'description', p.description, 'logo_props', p.logo_props,
      'cover_image', p.cover_image, 'cover_image_url', p.cover_image),
    'workspace_detail', jsonb_build_object('id', w.id, 'name', w.name, 'slug', w.slug, 'logo_url', w.logo_url))
  FROM issues i JOIN projects p ON p.id = i.project_id JOIN workspaces w ON w.id = i.workspace_id WHERE i.id = issue
$$;

CREATE FUNCTION comment_reaction_answer(r comment_reactions) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('id', r.id, 'comment', r.comment_id, 'actor', r.actor_id, 'reaction', r.reaction, 'display_name', u.display_name, 'project', c.project_id, 'workspace', c.workspace_id,
    'created_at', plane_time(r.created_at), 'updated_at', plane_time(r.created_at))
  FROM issue_comments c, users u WHERE c.id = r.comment_id AND u.id = r.actor_id
$$;

CREATE OR REPLACE FUNCTION comment_answer(c issue_comments) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT row_answer(to_jsonb(c)) || issue_place(c.issue_id) || jsonb_build_object('actor', c.actor_id, 'created_by', c.actor_id, 'updated_by', c.actor_id,
    'comment_json', '{}'::jsonb, 'attachments', '[]'::jsonb, 'parent', NULL, 'external_id', NULL, 'external_source', NULL,
    'is_member', EXISTS (SELECT 1 FROM project_members m WHERE m.project_id = c.project_id AND m.user_id = c.actor_id),
    'actor_detail', (SELECT user_answer(u) FROM users u WHERE u.id = c.actor_id),
    'comment_reactions', (SELECT COALESCE(jsonb_agg(comment_reaction_answer(r) ORDER BY r.created_at), '[]') FROM comment_reactions r WHERE r.comment_id = c.id))
$$;

-- The line that says who created a work item has no field; older lines kept a state's id as its value.
CREATE OR REPLACE FUNCTION activity_answer(a issue_activities) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT issue_place(a.issue_id) || jsonb_build_object('id', a.id, 'verb', a.verb, 'field', CASE WHEN a.verb = 'created' AND a.field = 'issue' THEN NULL ELSE a.field END,
    'comment', a.comment, 'actor', a.actor_id, 'attachments', '[]'::jsonb, 'issue_comment', NULL, 'epoch', EXTRACT(EPOCH FROM a.created_at),
    'old_value', COALESCE(was.name, a.old_value), 'new_value', CASE WHEN a.verb = 'created' AND a.field = 'issue' THEN NULL ELSE COALESCE(now.name, a.new_value) END,
    'old_identifier', COALESCE(a.old_identifier, was.id), 'new_identifier', COALESCE(a.new_identifier, now.id),
    'created_at', plane_time(a.created_at), 'updated_at', plane_time(a.created_at),
    'actor_detail', (SELECT user_answer(u) FROM users u WHERE u.id = a.actor_id))
  FROM (SELECT) one
  LEFT JOIN states was ON a.field = 'state' AND was.id::text = a.old_value
  LEFT JOIN states now ON a.field = 'state' AND now.id::text = a.new_value
$$;

CREATE FUNCTION link_answer(l issue_links) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT row_answer(to_jsonb(l)) || jsonb_build_object('issue', l.issue_id, 'project', l.project_id, 'workspace', l.workspace_id, 'updated_by', l.created_by,
    'created_by_detail', (SELECT user_answer(u) FROM users u WHERE u.id = l.created_by))
$$;

CREATE FUNCTION reaction_answer(r issue_reactions) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT row_answer(to_jsonb(r)) || jsonb_build_object('issue', r.issue_id, 'project', i.project_id, 'workspace', i.workspace_id, 'actor', r.actor_id,
    'display_name', u.display_name, 'actor_detail', user_answer(u))
  FROM issues i, users u WHERE i.id = r.issue_id AND u.id = r.actor_id
$$;

-- `attributes`, `asset_url`, `created_by` and `updated_*` are what Plane's web app reads.
CREATE FUNCTION attachment_answer(a issue_attachments) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('id', a.id, 'issue_id', a.issue_id, 'project_id', a.project_id, 'workspace_id', a.workspace_id, 'uploaded_by', a.uploaded_by,
    'filename', a.filename, 'content_type', a.content_type, 'size_bytes', a.size_bytes, 'storage_key', a.storage_key, 'asset_url', a.storage_key,
    'attributes', jsonb_build_object('name', a.filename, 'type', a.content_type, 'size', a.size_bytes),
    'created_by', a.uploaded_by, 'updated_by', a.uploaded_by, 'created_at', plane_time(a.created_at), 'updated_at', plane_time(a.created_at))
$$;

-- One work item opened by someone, with what the page asked to come along (`expand`, separated by commas).
CREATE FUNCTION issue_detail(i issues, person UUID, expand TEXT) RETURNS JSONB LANGUAGE sql STABLE AS $$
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
$$;

-- What someone may open of a project's work items: a guest only what they created, unless the project
-- shows them everything.
CREATE FUNCTION may_see_issue(i issues, person UUID) RETURNS BOOLEAN LANGUAGE sql STABLE AS $$
  SELECT i.created_by IS NOT DISTINCT FROM person OR NOT EXISTS (SELECT 1 FROM project_members m JOIN projects p ON p.id = m.project_id
    WHERE m.project_id = i.project_id AND m.user_id = person AND m.role = 5 AND NOT p.guest_view_all_features)
$$;

-- A draft names its cycle and modules itself, since it is in none yet.
CREATE FUNCTION draft_answer(i issues) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT issue_card(i) || jsonb_build_object('cycle_id', i.draft_links -> 'cycle_id', 'module_ids', COALESCE(NULLIF(i.draft_links -> 'module_ids', 'null'), '[]'),
    'description_html', i.description_html)
$$;

-- How the work item at the other end sees a relation.
CREATE FUNCTION other_side(relation TEXT) RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE relation WHEN 'blocked_by' THEN 'blocking' WHEN 'blocking' THEN 'blocked_by' WHEN 'start_before' THEN 'start_after' WHEN 'start_after' THEN 'start_before'
    WHEN 'finish_before' THEN 'finish_after' WHEN 'finish_after' THEN 'finish_before' ELSE relation END
$$;

-- The work items another one is related to, as it sees each relation. Only one side is stored.
CREATE FUNCTION related_issues(issue UUID) RETURNS TABLE (kind TEXT, answer JSONB, at TIMESTAMPTZ) LANGUAGE sql STABLE AS $$
  SELECT r.kind, issue_card(x) || jsonb_build_object('relation_type', r.kind), r.created_at
  FROM (SELECT relation_type AS kind, related_issue_id AS other, created_at FROM issue_relations WHERE issue_id = issue
    UNION ALL SELECT other_side(relation_type), issue_id, created_at FROM issue_relations WHERE related_issue_id = issue) r
  JOIN issues x ON x.id = r.other WHERE NOT x.is_draft
$$;

-- "blocking" was stored as asked; now a relation is kept once, from the side of the one that waits.
INSERT INTO issue_relations (id, issue_id, related_issue_id, relation_type, created_by, created_at)
SELECT gen_random_uuid(), r.related_issue_id, r.issue_id, 'blocked_by', r.created_by, r.created_at FROM issue_relations r WHERE r.relation_type = 'blocking'
ON CONFLICT DO NOTHING;
DELETE FROM issue_relations WHERE relation_type = 'blocking';
