-- Members, invitations, a person's settings and their home page, as Plane's web app reads and edits them.

-- What a member chose for themself in a workspace: `home` and `sidebar` hold one object per widget or
-- entry they changed, `navigation` the sidebar's own settings, `rich_filters` the workspace view's.
ALTER TABLE workspace_members ADD COLUMN preferences JSONB NOT NULL DEFAULT '{}'::jsonb;
-- The settings that have no column of their own, by the names Plane gives them.
ALTER TABLE user_profiles ADD COLUMN settings JSONB NOT NULL DEFAULT '{}'::jsonb;
ALTER TABLE user_profiles ADD COLUMN notifications JSONB NOT NULL DEFAULT '{}'::jsonb;
ALTER TABLE workspace_invites ADD COLUMN message TEXT, ADD COLUMN updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();
ALTER TABLE stickies ADD COLUMN background_color TEXT, ADD COLUMN logo_props JSONB NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN description JSONB NOT NULL DEFAULT '{}'::jsonb;
ALTER TABLE stickies ALTER COLUMN color DROP NOT NULL, ALTER COLUMN color DROP DEFAULT;

CREATE TABLE quick_links (
  id UUID PRIMARY KEY,
  workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
  owner_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  url TEXT NOT NULL,
  title TEXT,
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(workspace_id, owner_id, url)
);

-- Who left a workspace, or was removed. Every check of access reads workspace_members, so the row there goes;
-- this one keeps their name beside what they wrote. The triggers cover every way in and out.
CREATE TABLE former_members (
  id UUID PRIMARY KEY,
  workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  role INTEGER NOT NULL,
  created_at TIMESTAMPTZ NOT NULL,
  left_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(workspace_id, user_id)
);
CREATE FUNCTION member_left() RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  -- A deleted workspace or person takes their memberships along, and leaves nobody to remember.
  INSERT INTO former_members (id, workspace_id, user_id, role, created_at)
  SELECT OLD.id, w.id, u.id, OLD.role, OLD.created_at FROM workspaces w, users u WHERE w.id = OLD.workspace_id AND u.id = OLD.user_id
  ON CONFLICT (workspace_id, user_id) DO UPDATE SET id = EXCLUDED.id, role = EXCLUDED.role, left_at = NOW();
  RETURN NULL;
END $$;
CREATE TRIGGER member_left AFTER DELETE ON workspace_members FOR EACH ROW EXECUTE FUNCTION member_left();
CREATE FUNCTION member_joined() RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  DELETE FROM former_members f WHERE f.workspace_id = NEW.workspace_id AND f.user_id = NEW.user_id;
  RETURN NULL;
END $$;
CREATE TRIGGER member_joined AFTER INSERT ON workspace_members FOR EACH ROW EXECUTE FUNCTION member_joined();

-- The page a list was asked for: a cursor is "<per_page>:<page>:<is_prev>", its page from 0; what is not one asks for the first.
CREATE FUNCTION list_cursor(cursor_text TEXT, per_page TEXT, usual INT, OUT size INT, OUT page INT) LANGUAGE sql IMMUTABLE AS $$
  SELECT GREATEST(1, LEAST(1000, COALESCE(NULLIF(substring(cursor_text FROM '^\s*(\d{1,6}):-?\d+'), '')::int,
      NULLIF(substring(per_page FROM '^\d{1,6}$'), '')::int, usual))),
    COALESCE(substring(cursor_text FROM '^\s*\d+:(\d{1,6})(?::|\s*$)')::int, 0)
$$;
CREATE FUNCTION list_page(results JSONB, total BIGINT, size INT, page INT) RETURNS JSONB LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object('grouped_by', NULL, 'sub_grouped_by', NULL, 'extra_stats', NULL, 'total_count', total, 'total_results', total,
    'count', jsonb_array_length(results), 'total_pages', CEIL(total::numeric / size), 'next_cursor', size || ':' || (page + 1) || ':0',
    'prev_cursor', size || ':' || (page - 1) || ':1', 'next_page_results', total > (page + 1)::bigint * size,
    'prev_page_results', page > 0 AND total > 0, 'results', results)
$$;

CREATE FUNCTION workspace_brief(w workspaces) RETURNS JSONB LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object('id', w.id, 'name', w.name, 'slug', w.slug, 'logo_url', w.logo_url)
$$;
CREATE FUNCTION project_brief(p projects) RETURNS JSONB LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object('id', p.id, 'identifier', p.identifier, 'name', p.name, 'description', p.description,
    'logo_props', p.logo_props, 'cover_image', p.cover_image, 'cover_image_url', p.cover_image)
$$;

-- The projects whose items a person may read: every one for an admin of the workspace, else theirs and the public ones.
CREATE FUNCTION open_projects(workspace UUID, actor UUID) RETURNS SETOF UUID LANGUAGE sql STABLE AS $$
  SELECT p.id FROM projects p JOIN workspace_members w ON w.workspace_id = p.workspace_id AND w.user_id = actor
  WHERE p.workspace_id = workspace AND (w.role >= 20 OR p.network <> 0
    OR EXISTS (SELECT 1 FROM project_members m WHERE m.project_id = p.id AND m.user_id = actor))
$$;

-- Whether the people of a project would be left with nobody to run it if this person went.
CREATE FUNCTION only_project_admin(workspace UUID, person UUID) RETURNS BOOLEAN LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM project_members m WHERE m.workspace_id = workspace AND m.user_id = person AND m.role >= 20
    AND EXISTS (SELECT 1 FROM project_members o WHERE o.project_id = m.project_id AND o.user_id <> person)
    AND NOT EXISTS (SELECT 1 FROM project_members o WHERE o.project_id = m.project_id AND o.user_id <> person AND o.role >= 20))
$$;

CREATE FUNCTION project_member_answer(m project_members) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('id', m.id, 'member', m.user_id, 'role', m.role, 'original_role', m.role, 'created_at', plane_time(m.created_at))
$$;

CREATE FUNCTION invite_answer(i workspace_invites) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('id', i.id, 'email', i.email, 'role', i.role, 'accepted', i.accepted, 'token', i.token, 'message', i.message,
    'workspace', workspace_brief(w), 'invite_link', '/workspace-invitations/?invitation_id=' || i.id || '&slug=' || w.slug || '&token=' || i.token,
    'responded_at', NULL, 'created_by', i.invited_by, 'updated_by', NULL, 'deleted_at', NULL,
    'created_at', plane_time(i.created_at), 'updated_at', plane_time(i.updated_at))
  FROM workspaces w WHERE w.id = i.workspace_id
$$;

CREATE FUNCTION sticky_answer(s stickies) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT row_answer(to_jsonb(s)) || jsonb_build_object('workspace', s.workspace_id, 'owner', s.owner_id, 'created_by', s.owner_id,
    'updated_by', NULL, 'deleted_at', NULL, 'description_binary', NULL, 'description_stripped', strip_tags(s.description_html))
$$;

CREATE FUNCTION quick_link_answer(q quick_links) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT row_answer(to_jsonb(q)) || jsonb_build_object('workspace', q.workspace_id, 'owner', q.owner_id, 'created_by', q.owner_id,
    'updated_by', NULL, 'project', NULL, 'deleted_at', NULL)
$$;

-- The home page's widgets and the sidebar's entries, as Plane first shows them.
CREATE FUNCTION home_widgets(preferences JSONB) RETURNS TABLE (key TEXT, answer JSONB) LANGUAGE sql IMMUTABLE AS $$
  SELECT k, '{"is_enabled": true, "config": {}}'::jsonb || jsonb_build_object('key', k, 'sort_order', place) || COALESCE(preferences #> ARRAY['home', k], '{}')
  FROM (VALUES ('my_stickies', 997), ('recents', 998), ('quick_links', 999)) widget (k, place)
$$;
CREATE FUNCTION sidebar_entries(preferences JSONB) RETURNS TABLE (key TEXT, answer JSONB) LANGUAGE sql IMMUTABLE AS $$
  SELECT k, jsonb_build_object('is_pinned', k IN ('drafts', 'your_work', 'stickies'), 'sort_order', 55535 + 10000 * n)
    || COALESCE(preferences #> ARRAY['sidebar', k], '{}')
  FROM unnest(ARRAY['views', 'active_cycles', 'analytics', 'drafts', 'your_work', 'archives', 'stickies']) WITH ORDINALITY entry (k, n)
$$;

CREATE OR REPLACE FUNCTION workspace_view_answer(m workspace_members) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT default_view_props() || m.view_props || jsonb_build_object(
    'id', m.id, 'workspace', m.workspace_id, 'user', m.user_id, 'rich_filters', COALESCE(m.preferences -> 'rich_filters', '{}'),
    'navigation_project_limit', COALESCE(m.preferences #> '{navigation,navigation_project_limit}', '10'),
    'navigation_control_preference', COALESCE(m.preferences #> '{navigation,navigation_control_preference}', '"ACCORDION"'),
    'created_at', plane_time(m.created_at), 'updated_at', plane_time(m.updated_at), 'deleted_at', NULL
  )
$$;

-- The profile's settings before anyone changes them. The port keeps no billing or mobile app: they are only remembered.
CREATE FUNCTION default_profile_settings() RETURNS JSONB LANGUAGE sql IMMUTABLE AS $$
  SELECT '{
    "billing_address": null, "billing_address_country": "US", "has_billing_address": false, "company_name": "",
    "notification_view_mode": "full", "is_smooth_cursor_enabled": false, "start_of_the_week": 0, "goals": {},
    "is_mobile_onboarded": true, "mobile_timezone_auto_set": false,
    "mobile_onboarding_step": {"workspace_join": true, "profile_complete": true, "workspace_create": true},
    "is_navigation_tour_completed": true, "has_marketing_email_consent": false, "is_subscribed_to_changelog": false,
    "product_tour": {"pages": false, "cycles": false, "intake": false, "modules": false, "work_items": false}
  }'::jsonb
$$;
-- The parts of `edit` that `known` names, each of the kind it has there; the rest of a body changes nothing.
CREATE FUNCTION known_settings(edit JSONB, known JSONB) RETURNS JSONB LANGUAGE sql IMMUTABLE AS $$
  SELECT COALESCE(jsonb_object_agg(e.key, e.value), '{}') FROM jsonb_each(edit) e JOIN jsonb_each(known) k ON k.key = e.key
  WHERE jsonb_typeof(e.value) = jsonb_typeof(k.value) OR (k.value = 'null' AND jsonb_typeof(e.value) = 'string')
$$;
CREATE OR REPLACE FUNCTION profile_answer(p user_profiles) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT default_profile_settings() || p.settings || jsonb_build_object(
    'id', p.id, 'user', p.user_id, 'theme', p.theme, 'role', p.role, 'use_case', p.use_case, 'language', p.language,
    'background_color', p.background_color, 'last_workspace_id', p.last_workspace_id, 'is_onboarded', p.is_onboarded,
    'onboarding_step', p.onboarding_step, 'is_tour_completed', p.is_tour_completed, 'is_app_rail_docked', p.is_app_rail_docked,
    'created_at', plane_time(p.created_at), 'updated_at', plane_time(p.updated_at)
  )
$$;
CREATE FUNCTION default_notification_settings() RETURNS JSONB LANGUAGE sql IMMUTABLE AS $$
  SELECT '{"property_change": true, "state_change": true, "comment": true, "mention": true, "issue_completed": true}'::jsonb
$$;
CREATE FUNCTION notification_settings_answer(p user_profiles) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT default_notification_settings() || p.notifications || jsonb_build_object('id', p.id, 'user', p.user_id, 'workspace', NULL, 'project', NULL,
    'created_by', NULL, 'updated_by', NULL, 'deleted_at', NULL, 'created_at', plane_time(p.created_at), 'updated_at', plane_time(p.updated_at))
$$;

-- What a person last opened, once per thing: opening it again moves it to the top.
DELETE FROM recent_visits older USING recent_visits newer
WHERE older.user_id = newer.user_id AND older.entity_name = newer.entity_name AND older.entity_identifier = newer.entity_identifier
  AND (older.visited_at, older.id) < (newer.visited_at, newer.id);
CREATE UNIQUE INDEX one_visit_per_entity ON recent_visits (user_id, entity_name, entity_identifier);

-- The thing a visit was to, as the home page shows it; null once it is gone or out of the person's reach.
CREATE FUNCTION visited(v recent_visits) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT CASE v.entity_name
    WHEN 'project' THEN (SELECT jsonb_build_object('id', p.id, 'name', p.name, 'logo_props', p.logo_props, 'identifier', p.identifier,
        'project_members', (SELECT COALESCE(jsonb_agg(m.user_id ORDER BY m.created_at), '[]') FROM project_members m WHERE m.project_id = p.id))
      FROM projects p WHERE p.id = v.entity_identifier AND p.archived_at IS NULL AND p.id IN (SELECT open_projects(v.workspace_id, v.user_id)))
    WHEN 'issue' THEN (SELECT jsonb_build_object('id', i.id, 'name', i.name, 'state', i.state_id, 'priority', i.priority, 'type', NULL,
        'sequence_id', i.sequence_id, 'project_id', i.project_id, 'project_identifier', p.identifier,
        'assignees', (SELECT COALESCE(jsonb_agg(a.user_id), '[]') FROM issue_assignees a WHERE a.issue_id = i.id))
      FROM issues i JOIN projects p ON p.id = i.project_id
      WHERE i.id = v.entity_identifier AND p.id IN (SELECT open_projects(v.workspace_id, v.user_id)))
    WHEN 'page' THEN (SELECT jsonb_build_object('id', g.id, 'name', g.name, 'logo_props', COALESCE(to_jsonb(g) -> 'logo_props', '{}'),
        'project_id', g.project_id, 'project_identifier', p.identifier, 'owned_by', g.owned_by)
      FROM pages g JOIN projects p ON p.id = g.project_id
      WHERE g.id = v.entity_identifier AND (g.access = 0 OR g.owned_by = v.user_id) AND p.id IN (SELECT open_projects(v.workspace_id, v.user_id)))
  END
$$;

-- One line of what a person did, with the item, the project and the workspace it was in.
CREATE FUNCTION activity_line(a issue_activities) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT activity_answer(a) || jsonb_build_object('project', a.project_id, 'workspace', a.workspace_id,
    'issue_detail', (SELECT jsonb_build_object('id', i.id, 'name', i.name, 'description_html', i.description_html, 'priority', i.priority,
      'start_date', i.start_date, 'target_date', i.target_date, 'sequence_id', i.sequence_id, 'sort_order', i.sort_order, 'is_draft', i.is_draft)
      FROM issues i WHERE i.id = a.issue_id),
    'project_detail', (SELECT project_brief(p) FROM projects p WHERE p.id = a.project_id),
    'workspace_detail', (SELECT workspace_brief(w) FROM workspaces w WHERE w.id = a.workspace_id))
$$;
