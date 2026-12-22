-- Cycles, modules, estimates, views, pages and favorites as Plane's web app reads them.
-- `viewer` is who asks: a favorite is theirs. The one-argument cycle_answer, module_answer and page_answer of
-- 0006 and 0007 stay for the replica still running while this one is applied; no query calls them any more.

CREATE FUNCTION is_favorite(viewer UUID, kind TEXT, thing UUID) RETURNS BOOLEAN LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM user_favorites f WHERE f.user_id = viewer AND f.entity_type = kind AND f.entity_identifier = thing)
$$;

-- The day a date column names; null when it is empty.
CREATE FUNCTION plane_day(t TEXT) RETURNS DATE LANGUAGE sql STABLE AS $$ SELECT left(NULLIF(t, ''), 10)::date $$;

CREATE FUNCTION today() RETURNS DATE LANGUAGE sql STABLE AS $$ SELECT (NOW() AT TIME ZONE 'UTC')::date $$;

-- A plain non-negative decimal: the only values a "points" estimate takes, and the only ones that add up.
CREATE FUNCTION is_points(value TEXT) RETURNS BOOLEAN LANGUAGE sql IMMUTABLE AS $$
  SELECT value ~ '^ *([0-9]+\.?[0-9]*|\.[0-9]+) *$'
$$;

-- What a work item weighs in a project that estimates in points; null when it has no such estimate.
CREATE FUNCTION issue_points(i issues) RETURNS FLOAT8 LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN is_points(p.value) THEN p.value::float8 END
  FROM estimate_points p JOIN estimates e ON e.id = p.estimate_id AND e.type = 'points'
  WHERE p.id = CASE WHEN i.estimate_point ~* '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' THEN i.estimate_point::uuid END
$$;

CREATE FUNCTION uses_points(project UUID) RETURNS BOOLEAN LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM projects p JOIN estimates e ON e.id = p.estimate_id WHERE p.id = project AND e.type = 'points')
$$;

CREATE FUNCTION cycle_items(cycle UUID) RETURNS UUID[] LANGUAGE sql STABLE AS $$
  SELECT COALESCE(array_agg(x.issue_id), '{}') FROM cycle_issues x WHERE x.cycle_id = cycle
$$;

CREATE FUNCTION module_items(module UUID) RETURNS UUID[] LANGUAGE sql STABLE AS $$
  SELECT COALESCE(array_agg(x.issue_id), '{}') FROM module_issues x WHERE x.module_id = module
$$;

-- The ones among `items` that count for progress: no archived, draft or untriaged work item.
CREATE FUNCTION counted_issues(items UUID[]) RETURNS SETOF issues LANGUAGE sql STABLE AS $$
  SELECT i.* FROM issues i JOIN states s ON s.id = i.state_id
  WHERE i.id = ANY (items) AND i.archived_at IS NULL AND NOT i.is_draft AND s.state_group <> 'triage'
$$;

-- How many work items, and how many points, each group of states holds.
CREATE FUNCTION work_progress(items UUID[]) RETURNS JSONB LANGUAGE sql STABLE AS $$
  WITH work AS (SELECT s.state_group AS grp, issue_points(i) AS points FROM counted_issues(items) i JOIN states s ON s.id = i.state_id)
  SELECT jsonb_build_object('total_issues', (SELECT COUNT(*) FROM work), 'total_estimate_points', (SELECT COALESCE(SUM(points), 0) FROM work))
    || jsonb_object_agg(g.name || '_issues', (SELECT COUNT(*) FROM work WHERE grp = g.name))
    || jsonb_object_agg(g.name || '_estimate_points', (SELECT COALESCE(SUM(points), 0) FROM work WHERE grp = g.name))
  FROM unnest(ARRAY['backlog', 'unstarted', 'started', 'completed', 'cancelled']) g (name)
$$;

-- The same work by assignee and by label, and what was left at the end of each day (null for the days to come;
-- at most ten years of them). `unit` is 'issues', or 'estimates' to add up points.
CREATE FUNCTION work_distribution(items UUID[], unit TEXT, first_day DATE, last_day DATE) RETURNS JSONB LANGUAGE sql STABLE AS $$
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
$$;

CREATE FUNCTION cycle_ended(c cycles) RETURNS BOOLEAN LANGUAGE sql STABLE AS $$ SELECT COALESCE(plane_day(c.end_date) < today(), FALSE) $$;

CREATE FUNCTION cycle_answer(c cycles, viewer UUID) RETURNS JSONB LANGUAGE sql STABLE AS $$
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
$$;

CREATE FUNCTION module_answer(m modules, viewer UUID) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT row_answer(to_jsonb(m)) || work_progress(module_items(m.id)) || jsonb_build_object(
    'project', m.project_id, 'workspace', m.workspace_id, 'is_favorite', is_favorite(viewer, 'module', m.id),
    'member_ids', (SELECT COALESCE(jsonb_agg(x.user_id), '[]') FROM module_members x WHERE x.module_id = m.id)
  )
$$;

CREATE FUNCTION module_link_answer(l module_links) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT row_answer(to_jsonb(l)) || jsonb_build_object('module', l.module_id, 'project', m.project_id, 'workspace', m.workspace_id)
  FROM modules m WHERE m.id = l.module_id
$$;

-- How many of the work items are sub-items of another one.
CREATE FUNCTION sub_item_count(items UUID[]) RETURNS BIGINT LANGUAGE sql STABLE AS $$
  SELECT COUNT(*) FROM counted_issues(items) i WHERE i.parent_id IS NOT NULL
$$;

-- Both distributions of a cycle's or a module's work, the one in points only where the project uses them.
CREATE FUNCTION work_details(project UUID, items UUID[], first_day DATE, last_day DATE) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'distribution', work_distribution(items, 'issues', first_day, last_day),
    'estimate_distribution', CASE WHEN uses_points(project) THEN work_distribution(items, 'estimates', first_day, last_day) ELSE '{}' END
  )
$$;

CREATE FUNCTION estimate_point_answer(p estimate_points) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT row_answer(to_jsonb(p)) || jsonb_build_object('estimate', p.estimate_id, 'project', e.project_id, 'workspace', e.workspace_id)
  FROM estimates e WHERE e.id = p.estimate_id
$$;

CREATE OR REPLACE FUNCTION estimate_answer(e estimates) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT row_answer(to_jsonb(e)) || jsonb_build_object('project', e.project_id, 'workspace', e.workspace_id,
    'points', (SELECT COALESCE(jsonb_agg(estimate_point_answer(p) ORDER BY p.key, p.created_at), '[]') FROM estimate_points p WHERE p.estimate_id = e.id))
$$;

CREATE FUNCTION view_answer(v issue_views, viewer UUID) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT row_answer(to_jsonb(v)) || jsonb_build_object('project', v.project_id, 'workspace', v.workspace_id,
    'query', v.filters, 'is_favorite', is_favorite(viewer, 'view', v.id))
$$;

-- A private page (access 1) is its owner's alone.
CREATE FUNCTION can_see(p pages, viewer UUID) RETURNS BOOLEAN LANGUAGE sql STABLE AS $$
  SELECT p.access = 0 OR COALESCE(p.owned_by = viewer, FALSE)
$$;

-- A page in a list: everything but its text.
CREATE FUNCTION page_answer(p pages, viewer UUID) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'id', p.id, 'name', p.name, 'color', p.color, 'access', p.access, 'is_locked', p.is_locked, 'owned_by', p.owned_by, 'parent', p.parent_id,
    'logo_props', p.logo_props, 'view_props', p.view_props, 'is_favorite', is_favorite(viewer, 'page', p.id),
    'project_id', p.project_id, 'project_ids', jsonb_build_array(p.project_id), 'workspace', p.workspace_id, 'workspace_id', p.workspace_id,
    'label_ids', (SELECT COALESCE(jsonb_agg(l.label_id), '[]') FROM page_labels l WHERE l.page_id = p.id),
    'created_by', p.created_by, 'updated_by', COALESCE(p.updated_by, p.created_by),
    'archived_at', plane_time(p.archived_at), 'created_at', plane_time(p.created_at), 'updated_at', plane_time(p.updated_at)
  )
$$;

CREATE FUNCTION page_detail(p pages, viewer UUID) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT page_answer(p, viewer) || jsonb_build_object('description_html', p.description_html)
$$;

CREATE FUNCTION page_version_answer(v page_versions) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('id', v.id, 'page', v.page_id, 'page_id', v.page_id, 'workspace', p.workspace_id, 'owned_by', v.owned_by,
    'description_html', v.description_html, 'created_by', v.owned_by, 'updated_by', v.owned_by,
    'last_saved_at', plane_time(v.created_at), 'created_at', plane_time(v.created_at), 'updated_at', plane_time(v.created_at))
  FROM pages p WHERE p.id = v.page_id
$$;

-- What a favorite may point at, as its reader sees it: no row for a thing that is gone or is someone else's.
CREATE FUNCTION favorite_target(kind TEXT, thing TEXT, viewer UUID)
RETURNS TABLE (id UUID, name TEXT, logo_props JSONB, project_id UUID, workspace_id UUID) LANGUAGE sql STABLE AS $$
  SELECT p.id, p.name, p.logo_props, p.id, p.workspace_id FROM projects p WHERE kind = 'project' AND p.id::text = lower(thing)
  UNION ALL SELECT c.id, c.name, c.logo_props, c.project_id, c.workspace_id FROM cycles c WHERE kind = 'cycle' AND c.id::text = lower(thing)
  UNION ALL SELECT m.id, m.name, m.logo_props, m.project_id, m.workspace_id FROM modules m WHERE kind = 'module' AND m.id::text = lower(thing)
  UNION ALL SELECT i.id, i.name, NULL, i.project_id, i.workspace_id FROM issues i WHERE kind = 'issue' AND i.id::text = lower(thing)
  UNION ALL SELECT v.id, v.name, v.logo_props, v.project_id, v.workspace_id FROM issue_views v
    WHERE kind = 'view' AND v.id::text = lower(thing) AND (v.access = 1 OR v.owned_by = viewer)
  UNION ALL SELECT p.id, p.name, p.logo_props, p.project_id, p.workspace_id FROM pages p
    WHERE kind = 'page' AND p.id::text = lower(thing) AND can_see(p, viewer)
$$;

CREATE FUNCTION favorite_answer(f user_favorites) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT row_answer(to_jsonb(f)) || jsonb_build_object('parent', f.parent_id, 'entity_data', (
    SELECT jsonb_build_object('id', t.id, 'name', t.name, 'logo_props', t.logo_props, 'project_id', t.project_id)
    FROM favorite_target(f.entity_type, f.entity_identifier::text, f.user_id) t))
$$;

-- How a person sees a cycle's or a module's work items: a list, until they change a part of it.
CREATE FUNCTION list_view_props(props JSONB) RETURNS JSONB LANGUAGE sql IMMUTABLE AS $$
  SELECT base || jsonb_build_object('rich_filters', '{}'::jsonb, 'display_filters', base -> 'display_filters' || '{"layout": "list", "group_by": null}') || COALESCE(props, '{}')
  FROM (SELECT default_view_props() AS base) one
$$;

-- The parts of an edit of those settings that are there to save.
CREATE FUNCTION edited_props(body JSONB) RETURNS JSONB LANGUAGE sql IMMUTABLE AS $$
  SELECT COALESCE(jsonb_object_agg(key, value), '{}') FROM jsonb_each(CASE jsonb_typeof(body) WHEN 'object' THEN body ELSE '{}' END)
  WHERE key IN ('filters', 'display_filters', 'display_properties', 'rich_filters') AND jsonb_typeof(value) = 'object'
$$;

-- One field of a row after an edit: what the edit leaves out stays, and a day sent as null is cleared.
CREATE FUNCTION edited_day(body JSONB, field TEXT, old TEXT) RETURNS TEXT LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN body ? field THEN plane_day(body ->> field)::text ELSE old END
$$;

CREATE FUNCTION edited_object(body JSONB, field TEXT, old JSONB) RETURNS JSONB LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN jsonb_typeof(body -> field) = 'object' THEN body -> field ELSE old END
$$;
