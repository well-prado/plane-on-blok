-- One page of work items as the web app lists them: of a project (`project`) or of all the caller is a
-- member of, archived or not, of one cycle or module when they are not null, only of `ids`, or only what
-- one person (`about`) created, has or follows.
-- `query` is the whole address: filters, group_by, sub_group_by, order_by, per_page and cursor, which is
-- "<per_page>:<page>:<is_prev>" with its page from 0; what is not one asks for the first page.
WITH asked AS (
  SELECT q.query, LEAST(1000, GREATEST(1, COALESCE(NULLIF(substring(q.query ->> 'per_page' FROM '^\d{1,6}$'), '')::int, substring(q.query ->> 'cursor' FROM '^\s*(\d{1,6}):-?\d+')::int, 100))) AS size,
    COALESCE(substring(q.query ->> 'cursor' FROM '^\s*\d+:(\d{1,6})(?::|\s*$)')::int, 0) AS page,
    CASE WHEN q.query ->> 'group_by' = 'state' THEN 'state_id' WHEN q.query ->> 'group_by' = ANY (g.known) THEN q.query ->> 'group_by'
      WHEN COALESCE(q.query ->> 'group_by', '') = '' AND q.query ->> 'layout' = 'kanban' THEN 'state_id' END AS grouped,
    CASE WHEN q.query ->> 'sub_group_by' = ANY (g.known) AND q.query ->> 'sub_group_by' <> q.query ->> 'group_by' THEN q.query ->> 'sub_group_by' END AS sub_grouped,
    ltrim(q.query ->> 'order_by', '-') AS sorted, COALESCE(q.query ->> 'order_by' LIKE '-%', FALSE) AS descending,
    issue_filter_tree(q.query) AS tree, (SELECT COALESCE((SELECT z.name FROM pg_timezone_names z WHERE z.name = u.user_timezone), 'UTC') FROM users u WHERE u.id = :user::uuid) AS zone,
    ARRAY(SELECT p.id FROM projects p WHERE CASE WHEN :project::text IS NOT NULL THEN p.id::text = lower(:project::text)
      ELSE p.workspace_id = :workspace::uuid AND p.archived_at IS NULL AND EXISTS (SELECT 1 FROM project_members m WHERE m.project_id = p.id AND m.user_id = :user::uuid) END) AS projects
  FROM (SELECT COALESCE(:query::jsonb, '{}') AS query) q, (SELECT ARRAY['state_id', 'state__group', 'priority', 'labels__id', 'assignees__id', 'issue_module__module_id',
    'cycle_id', 'project_id', 'created_by', 'target_date', 'start_date'] AS known) g
), found AS (
  SELECT i.id, i.created_at, i.sequence_id, a.descending,
    CASE a.sorted WHEN 'sort_order' THEN i.sort_order WHEN 'sequence_id' THEN i.sequence_id
      WHEN 'priority' THEN -array_position(ARRAY['urgent', 'high', 'medium', 'low', 'none'], i.priority)::float8
      WHEN 'state__group' THEN array_position(ARRAY['backlog', 'unstarted', 'started', 'completed', 'cancelled'], s.state_group)
      WHEN 'updated_at' THEN EXTRACT(EPOCH FROM i.updated_at) WHEN 'completed_at' THEN EXTRACT(EPOCH FROM i.completed_at) WHEN 'archived_at' THEN EXTRACT(EPOCH FROM i.archived_at)
      WHEN 'created_at' THEN EXTRACT(EPOCH FROM i.created_at) END * CASE WHEN a.descending THEN -1 ELSE 1 END AS place,
    CASE a.sorted WHEN 'state__name' THEN s.name WHEN 'target_date' THEN NULLIF(i.target_date, '') WHEN 'start_date' THEN NULLIF(i.start_date, '')
      WHEN 'labels__name' THEN (SELECT MIN(l.name) FROM issue_labels x JOIN labels l ON l.id = x.label_id WHERE x.issue_id = i.id)
      WHEN 'assignees__first_name' THEN (SELECT MIN(u.first_name) FROM issue_assignees x JOIN users u ON u.id = x.user_id WHERE x.issue_id = i.id)
      WHEN 'issue_module__module__name' THEN (SELECT MIN(m.name) FROM module_issues x JOIN modules m ON m.id = x.module_id WHERE x.issue_id = i.id) END AS word
  FROM asked a, issues i JOIN states s ON s.id = i.state_id
  WHERE i.project_id = ANY (a.projects) AND NOT i.is_draft
    AND CASE WHEN :archived::boolean THEN i.archived_at IS NOT NULL ELSE i.archived_at IS NULL AND s.state_group <> 'triage' END
    AND (:cycle::text IS NULL OR EXISTS (SELECT 1 FROM cycle_issues x WHERE x.issue_id = i.id AND x.cycle_id::text = lower(:cycle::text)))
    AND (:module::text IS NULL OR EXISTS (SELECT 1 FROM module_issues x WHERE x.issue_id = i.id AND x.module_id::text = lower(:module::text)))
    AND (:ids::text IS NULL OR i.id::text = ANY (regexp_split_to_array(lower(:ids::text), '\s*,\s*')))
    AND (:about::text IS NULL OR i.created_by::text = lower(:about::text) OR EXISTS (SELECT 1 FROM issue_assignees x WHERE x.issue_id = i.id AND x.user_id::text = lower(:about::text))
      OR EXISTS (SELECT 1 FROM issue_subscribers x WHERE x.issue_id = i.id AND x.user_id::text = lower(:about::text)))
    -- A guest sees only what they created, unless the project shows them everything.
    AND (i.created_by = :user::uuid OR NOT EXISTS (SELECT 1 FROM project_members m JOIN projects p ON p.id = m.project_id
      WHERE m.project_id = i.project_id AND m.user_id = :user::uuid AND m.role = 5 AND NOT p.guest_view_all_features))
    AND (a.tree IS NULL OR issue_passes(i, a.tree, a.zone))
), placed AS (
  SELECT f.id, g.name AS grp, s.name AS sub, ROW_NUMBER() OVER (PARTITION BY g.name, s.name ORDER BY f.place NULLS LAST,
    CASE WHEN NOT f.descending THEN f.word END NULLS LAST, CASE WHEN f.descending THEN f.word END DESC NULLS LAST, f.created_at DESC, f.sequence_id DESC) AS n
  FROM asked a, found f JOIN issues i ON i.id = f.id, LATERAL issue_columns(i, a.grouped) g (name), LATERAL issue_columns(i, a.sub_grouped) s (name)
), shown AS (
  SELECT p.grp, p.sub, jsonb_agg(issue_card(i) ORDER BY p.n) AS list, COUNT(*) AS size
  FROM asked a, placed p JOIN issues i ON i.id = p.id WHERE p.n > a.page::bigint * a.size AND p.n <= (a.page + 1)::bigint * a.size GROUP BY 1, 2
), cells AS (
  SELECT z.grp, z.sub, z.total, COALESCE(s.list, '[]') AS list, COALESCE(s.size, 0) AS size
  FROM (SELECT p.grp, p.sub, COUNT(*) AS total FROM placed p GROUP BY 1, 2) z LEFT JOIN shown s ON s.grp = z.grp AND s.sub = z.sub
), columns AS (
  SELECT k.name, jsonb_build_object('total_results', (SELECT COUNT(DISTINCT p.id) FROM placed p WHERE p.grp = k.name), 'results', CASE WHEN a.sub_grouped IS NULL
    THEN COALESCE((SELECT c.list FROM cells c WHERE c.grp = k.name), '[]')
    ELSE COALESCE((SELECT jsonb_object_agg(c.sub, jsonb_build_object('results', c.list, 'total_results', c.total)) FROM cells c WHERE c.grp = k.name), '{}') END) AS answer
  FROM asked a, LATERAL (SELECT b.name FROM board_columns(a.projects, a.grouped) b (name) UNION SELECT c.grp FROM cells c) k WHERE a.grouped IS NOT NULL
)
SELECT jsonb_build_object(
  'grouped_by', a.grouped, 'sub_grouped_by', a.sub_grouped, 'extra_stats', NULL,
  'total_count', t.total, 'total_results', t.total, 'count', t.size, 'total_pages', CEIL(t.longest::numeric / a.size),
  'next_page_results', t.longest > (a.page + 1)::bigint * a.size, 'prev_page_results', a.page > 0 AND t.total > 0,
  'next_cursor', a.size || ':' || (a.page + 1) || ':0', 'prev_cursor', a.size || ':' || (a.page - 1) || ':1',
  'results', CASE WHEN a.grouped IS NULL THEN COALESCE((SELECT c.list FROM cells c), '[]') ELSE COALESCE((SELECT jsonb_object_agg(c.name, c.answer) FROM columns c), '{}') END
) AS page
FROM asked a, (SELECT (SELECT COUNT(*) FROM found) AS total, COALESCE(MAX(c.total), 0) AS longest, COALESCE(SUM(c.size), 0) AS size FROM cells c) t
