-- Searching a workspace and counting its work items, as the web app asks for them.

-- When a work item joined a cycle or a module; for the ones already there, when it was created.
ALTER TABLE cycle_issues ADD COLUMN created_at TIMESTAMPTZ NOT NULL DEFAULT NOW();
ALTER TABLE module_issues ADD COLUMN created_at TIMESTAMPTZ NOT NULL DEFAULT NOW();
UPDATE cycle_issues x SET created_at = i.created_at FROM issues i WHERE i.id = x.issue_id;
UPDATE module_issues x SET created_at = i.created_at FROM issues i WHERE i.id = x.issue_id;

-- The projects whose work items someone may see all of, or search in.
CREATE FUNCTION projects_of(workspace UUID, person UUID) RETURNS SETOF projects LANGUAGE sql STABLE AS $$
  SELECT p.* FROM projects p WHERE p.workspace_id = workspace AND p.archived_at IS NULL AND EXISTS (SELECT 1 FROM project_members m WHERE m.project_id = p.id AND m.user_id = person)
$$;

-- Whether some text has what was searched for, in any case; an empty search finds everything.
CREATE FUNCTION has_words(search TEXT, VARIADIC texts TEXT[]) RETURNS BOOLEAN LANGUAGE sql IMMUTABLE AS $$
  SELECT COALESCE(btrim(search), '') = '' OR EXISTS (SELECT 1 FROM unnest(texts) t (words) WHERE strpos(lower(t.words), lower(btrim(search))) > 0)
$$;

-- A work item is found by its name, its number or its project's letters.
CREATE FUNCTION issue_found(i issues, identifier TEXT, search TEXT) RETURNS BOOLEAN LANGUAGE sql IMMUTABLE AS $$
  SELECT has_words(search, i.name, identifier, identifier || '-' || i.sequence_id) OR i.sequence_id::text IN (SELECT (regexp_matches(search, '\m\d+\M', 'g'))[1])
$$;

CREATE FUNCTION cycle_status(c cycles) RETURNS TEXT LANGUAGE sql STABLE AS $$
  SELECT CASE WHEN NULLIF(c.start_date, '') IS NULL OR NULLIF(c.end_date, '') IS NULL THEN 'DRAFT' WHEN left(c.start_date, 10) > CURRENT_DATE::text THEN 'UPCOMING'
    WHEN left(c.end_date, 10) < CURRENT_DATE::text THEN 'COMPLETED' ELSE 'CURRENT' END
$$;

-- One kind of thing to mention or link to, the newest first.
CREATE FUNCTION found_entities(kind TEXT, workspace UUID, person UUID, member_role INT, project UUID, search TEXT, most INT) RETURNS JSONB LANGUAGE sql STABLE AS $$
  WITH seen AS (SELECT p.*, w.slug FROM projects_of(workspace, person) p JOIN workspaces w ON w.id = p.workspace_id WHERE project IS NULL OR p.id = project), hit AS (
    SELECT u.date_joined AS at, jsonb_build_object('member__avatar_url', COALESCE(u.avatar, ''), 'member__display_name', u.display_name, 'member__id', u.id) AS answer
    FROM users u WHERE kind = 'user_mention' AND NOT u.is_bot AND u.is_active AND has_words(search, u.first_name, u.last_name, u.display_name) AND CASE WHEN project IS NULL
      THEN EXISTS (SELECT 1 FROM workspace_members m WHERE m.workspace_id = workspace AND m.user_id = u.id) ELSE EXISTS (SELECT 1 FROM project_members m WHERE m.project_id = project AND m.user_id = u.id) END
    UNION ALL SELECT p.created_at, jsonb_build_object('name', p.name, 'id', p.id, 'identifier', p.identifier, 'logo_props', p.logo_props, 'workspace__slug', w.slug)
    FROM projects p JOIN workspaces w ON w.id = p.workspace_id WHERE kind = 'project' AND p.workspace_id = workspace AND has_words(search, p.name, p.identifier)
      AND ((p.network = 2 AND member_role > 5) OR EXISTS (SELECT 1 FROM project_members m WHERE m.project_id = p.id AND m.user_id = person))
    UNION ALL SELECT i.created_at, jsonb_build_object('name', i.name, 'id', i.id, 'sequence_id', i.sequence_id, 'project__identifier', p.identifier, 'project_id', p.id, 'priority', i.priority, 'state_id', i.state_id, 'type_id', NULL)
    FROM seen p JOIN issues i ON i.project_id = p.id JOIN states s ON s.id = i.state_id
    WHERE kind = 'issue' AND i.archived_at IS NULL AND NOT i.is_draft AND s.state_group <> 'triage' AND issue_found(i, p.identifier, search) AND may_see_issue(i, person)
    UNION ALL SELECT c.created_at, jsonb_build_object('name', c.name, 'id', c.id, 'project_id', p.id, 'project__identifier', p.identifier, 'status', cycle_status(c), 'workspace__slug', p.slug)
    FROM seen p JOIN cycles c ON c.project_id = p.id WHERE kind = 'cycle' AND has_words(search, c.name)
    UNION ALL SELECT m.created_at, jsonb_build_object('name', m.name, 'id', m.id, 'project_id', p.id, 'project__identifier', p.identifier, 'status', m.status, 'workspace__slug', p.slug)
    FROM seen p JOIN modules m ON m.project_id = p.id WHERE kind = 'module' AND has_words(search, m.name)
    UNION ALL SELECT g.created_at, jsonb_build_object('name', g.name, 'id', g.id, 'logo_props', g.logo_props, 'projects__id', p.id, 'workspace__slug', p.slug)
    FROM seen p JOIN pages g ON g.project_id = p.id WHERE kind = 'page' AND g.access = 0 AND has_words(search, g.name)
  )
  SELECT COALESCE(jsonb_agg(h.answer ORDER BY h.at DESC), '[]') FROM (SELECT * FROM hit ORDER BY at DESC LIMIT most) h
$$;

-- The days an analytics page asks for by name; both null for all of them.
CREATE FUNCTION asked_days(named TEXT) RETURNS TABLE (since DATE, until DATE) LANGUAGE sql STABLE AS $$
  SELECT CASE named WHEN 'yesterday' THEN CURRENT_DATE - 1 WHEN 'last_7_days' THEN CURRENT_DATE - 7 WHEN 'last_30_days' THEN CURRENT_DATE - 30 WHEN 'last_3_months' THEN CURRENT_DATE - 90 END,
    CASE WHEN named = 'yesterday' THEN CURRENT_DATE - 1 WHEN named IN ('last_7_days', 'last_30_days', 'last_3_months') THEN CURRENT_DATE END
$$;
CREATE FUNCTION in_asked_days(at TIMESTAMPTZ, named TEXT) RETURNS BOOLEAN LANGUAGE sql STABLE AS $$
  SELECT COALESCE(at::date BETWEEN d.since AND d.until, TRUE) FROM asked_days(named) d
$$;

-- The projects an analytics page counts: the caller's, less the ones a guest sees only a part of.
CREATE FUNCTION counted_projects(workspace UUID, person UUID, asked TEXT, project UUID) RETURNS SETOF projects LANGUAGE sql STABLE AS $$
  SELECT p.* FROM projects_of(workspace, person) p WHERE (project IS NULL OR p.id = project)
    AND (COALESCE(asked, '') = '' OR p.id::text = ANY (string_to_array(lower(asked), ',')))
    AND (p.guest_view_all_features OR EXISTS (SELECT 1 FROM project_members m WHERE m.project_id = p.id AND m.user_id = person AND m.role > 5))
$$;
CREATE FUNCTION counted_issues(workspace UUID, person UUID, query JSONB, project UUID) RETURNS SETOF issues LANGUAGE sql STABLE AS $$
  SELECT i.* FROM counted_projects(workspace, person, query ->> 'project_ids', project) p JOIN issues i ON i.project_id = p.id JOIN states s ON s.id = i.state_id
  WHERE i.archived_at IS NULL AND NOT i.is_draft AND s.state_group <> 'triage'
    AND (query ->> 'cycle_id' IS NULL OR EXISTS (SELECT 1 FROM cycle_issues x WHERE x.issue_id = i.id AND x.cycle_id::text = lower(query ->> 'cycle_id')))
    AND (query ->> 'cycle_id' IS NOT NULL OR query ->> 'module_id' IS NULL OR EXISTS (SELECT 1 FROM module_issues x WHERE x.issue_id = i.id AND x.module_id::text = lower(query ->> 'module_id')))
$$;

-- Where a work item stands on an axis of a chart: once for each label, person, cycle or module it has,
-- and once with no key when it has none.
CREATE FUNCTION chart_places(i issues, axis TEXT) RETURNS TABLE (key TEXT, name TEXT) LANGUAGE sql STABLE AS $$
  SELECT v.key, v.name FROM (SELECT) one LEFT JOIN LATERAL (
    SELECT s.id::text AS key, s.name FROM states s WHERE axis = 'STATES' AND s.id = i.state_id
    UNION ALL SELECT s.state_group, s.state_group FROM states s WHERE axis = 'STATE_GROUPS' AND s.id = i.state_id
    UNION ALL SELECT l.id::text, l.name FROM issue_labels x JOIN labels l ON l.id = x.label_id WHERE axis = 'LABELS' AND x.issue_id = i.id
    UNION ALL SELECT u.id::text, u.display_name FROM issue_assignees x JOIN users u ON u.id = x.user_id WHERE axis = 'ASSIGNEES' AND x.issue_id = i.id
    UNION ALL SELECT c.id::text, c.name FROM cycle_issues x JOIN cycles c ON c.id = x.cycle_id WHERE axis = 'CYCLES' AND x.issue_id = i.id
    UNION ALL SELECT m.id::text, m.name FROM module_issues x JOIN modules m ON m.id = x.module_id WHERE axis = 'MODULES' AND x.issue_id = i.id
    UNION ALL SELECT u.id::text, u.display_name FROM users u WHERE axis = 'CREATED_BY' AND u.id = i.created_by
    UNION ALL SELECT e.key::text, e.value FROM estimate_points e WHERE axis = 'ESTIMATE_POINTS' AND e.id::text = i.estimate_point
    UNION ALL SELECT w.word, w.word FROM (SELECT CASE axis WHEN 'PRIORITY' THEN i.priority WHEN 'START_DATE' THEN left(NULLIF(i.start_date, ''), 10) WHEN 'TARGET_DATE' THEN left(NULLIF(i.target_date, ''), 10)
      WHEN 'CREATED_AT' THEN i.created_at::date::text WHEN 'COMPLETED_AT' THEN i.completed_at::date::text END AS word) w WHERE w.word IS NOT NULL
  ) v ON TRUE
$$;

-- A chart by one axis, or by one and split by another; `schema` names what it is split by.
CREATE FUNCTION custom_chart(workspace UUID, person UUID, query JSONB, project UUID) RETURNS JSONB LANGUAGE sql STABLE AS $$
  WITH cell AS (
    SELECT a.key, a.name, COALESCE(g.key, 'none') AS part, COALESCE(g.name, 'None') AS part_name, COUNT(DISTINCT i.id) AS size
    FROM counted_issues(workspace, person, query, project) i, LATERAL chart_places(i, COALESCE(query ->> 'x_axis', 'PRIORITY')) a, LATERAL chart_places(i, COALESCE(NULLIF(query ->> 'group_by', ''), '-')) g
    WHERE in_asked_days(i.created_at, query ->> 'date_filter') GROUP BY 1, 2, 3, 4
  ), bar AS (
    SELECT c.key, c.name, SUM(c.size) AS size, jsonb_object_agg(c.part, c.size) AS parts FROM cell c GROUP BY 1, 2
  )
  SELECT CASE WHEN COALESCE(query ->> 'group_by', '') = ''
    THEN jsonb_build_object('data', (SELECT COALESCE(jsonb_agg(jsonb_build_object('key', COALESCE(b.key, 'None'), 'name', COALESCE(b.name, 'None'), 'count', b.size) ORDER BY b.key NULLS LAST), '[]') FROM bar b), 'schema', '{}'::jsonb)
    ELSE jsonb_build_object('data', (SELECT COALESCE(jsonb_agg(b.parts || jsonb_build_object('key', COALESCE(b.key, 'none'), 'name', COALESCE(b.name, 'None'), 'count', b.size) ORDER BY b.size DESC, b.key), '[]') FROM bar b),
      'schema', (SELECT COALESCE(jsonb_object_agg(c.part, c.part_name), '{}') FROM cell c)) END
$$;

-- What was created and what was done over time: by month since the project (or the workspace) began or
-- in the days asked for, by day along a cycle or a module.
CREATE FUNCTION progress_chart(workspace UUID, person UUID, query JSONB, project UUID) RETURNS JSONB LANGUAGE sql STABLE AS $$
  WITH span AS (
    SELECT CASE WHEN query ->> 'cycle_id' IS NOT NULL THEN (SELECT left(NULLIF(c.start_date, ''), 10)::date FROM cycles c WHERE c.id::text = lower(query ->> 'cycle_id') AND c.workspace_id = workspace)
        WHEN query ->> 'module_id' IS NOT NULL THEN (SELECT left(NULLIF(m.start_date, ''), 10)::date FROM modules m WHERE m.id::text = lower(query ->> 'module_id') AND m.workspace_id = workspace)
        ELSE COALESCE(d.since, date_trunc('month', COALESCE((SELECT p.created_at FROM projects p WHERE p.id = project), (SELECT w.created_at FROM workspaces w WHERE w.id = workspace)))::date) END AS since,
      CASE WHEN query ->> 'cycle_id' IS NOT NULL THEN (SELECT left(NULLIF(c.end_date, ''), 10)::date FROM cycles c WHERE c.id::text = lower(query ->> 'cycle_id') AND c.workspace_id = workspace)
        WHEN query ->> 'module_id' IS NOT NULL THEN (SELECT left(NULLIF(m.target_date, ''), 10)::date FROM modules m WHERE m.id::text = lower(query ->> 'module_id') AND m.workspace_id = workspace)
        ELSE CURRENT_DATE END AS until,
      query ->> 'cycle_id' IS NOT NULL OR query ->> 'module_id' IS NOT NULL AS daily
    FROM asked_days(query ->> 'date_filter') d
  ), joined AS (
    SELECT i.id, CASE WHEN NOT s.daily THEN date_trunc('month', i.created_at)::date ELSE COALESCE((SELECT x.created_at FROM cycle_issues x WHERE x.issue_id = i.id AND x.cycle_id::text = lower(query ->> 'cycle_id')),
        (SELECT x.created_at FROM module_issues x WHERE x.issue_id = i.id AND x.module_id::text = lower(query ->> 'module_id')))::date END AS at, t.state_group = 'completed' AS done
    FROM span s, counted_issues(workspace, person, query, project) i JOIN states t ON t.id = i.state_id
    WHERE s.daily OR in_asked_days(i.created_at, query ->> 'date_filter')
  ), point AS (
    SELECT g.at::date AS at, COUNT(j.id) AS made, COUNT(j.id) FILTER (WHERE j.done) AS done, s.daily
    FROM span s, LATERAL generate_series(CASE WHEN s.daily THEN s.since ELSE date_trunc('month', s.since)::date END, s.until, CASE WHEN s.daily THEN INTERVAL '1 day' ELSE INTERVAL '1 month' END) g (at)
    LEFT JOIN joined j ON j.at = g.at::date GROUP BY g.at, s.daily
  )
  SELECT CASE WHEN s.since IS NULL OR s.until IS NULL THEN '{"data": [], "schema": {}}'::jsonb ELSE jsonb_build_object('schema', '{"completed_issues": "completed_issues", "created_issues": "created_issues"}'::jsonb,
    'data', (SELECT COALESCE(jsonb_agg(jsonb_build_object('key', p.at::text, 'name', p.at::text, 'count', CASE WHEN p.daily THEN p.made + p.done ELSE p.made END, 'completed_issues', p.done, 'created_issues', p.made) ORDER BY p.at), '[]') FROM point p)) END
  FROM span s
$$;

-- A visitor's comment is cleaned as plain HTML, where the editor's own image tag would be dropped: its
-- images go through as <img>, and one that names a file sent to Plane comes back as the editor's.
CREATE FUNCTION plain_images(html TEXT) RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
  SELECT regexp_replace(html, '<image-component(\s[^>]*)?>\s*(</image-component>)?', '<img\1>', 'gi')
$$;
CREATE FUNCTION editor_images(html TEXT) RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
  SELECT regexp_replace(html, '<img ([^>]*src="[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}"[^>]*)>', '<image-component \1></image-component>', 'g')
$$;

-- An address as Plane keeps it: http:// is added when it names no scheme.
CREATE FUNCTION web_address(address TEXT) RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN address ~* '^https?://' THEN address ELSE 'http://' || NULLIF(btrim(address), '') END
$$;
