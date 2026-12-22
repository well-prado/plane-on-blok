-- One page of a project's work items (or of its archived ones), whole or per column of a board
-- (`group_by` state_id, state or priority; layout=kanban means state_id). A cursor is
-- "<per_page>:<page>:<is_prev>", its page from 0; what is not one asks for the first page.
WITH asked AS (
  SELECT cursor.size, cursor.page, kind.grouped,
    regexp_split_to_array(NULLIF(btrim(:priority::text), ''), '\s*,\s*') AS priorities,
    regexp_split_to_array(NULLIF(btrim(:state::text), ''), '\s*,\s*') AS states,
    regexp_split_to_array(NULLIF(btrim(:state_group::text), ''), '\s*,\s*') AS state_groups
  FROM (
    SELECT LEAST(200, COALESCE(NULLIF(substring(:cursor::text FROM '^\s*(\d{1,6}):-?\d+'), '')::int, NULLIF(substring(:per_page::text FROM '^\d{1,6}$'), '')::int, 100)) AS size,
      COALESCE(substring(:cursor::text FROM '^\s*\d+:(\d{1,6})(?::|\s*$)')::int, 0) AS page
  ) cursor, (
    SELECT CASE WHEN :group_by::text IN ('state_id', 'state', 'priority') THEN :group_by::text
      WHEN COALESCE(:group_by::text, '') = '' AND :layout::text = 'kanban' THEN 'state_id' END AS grouped
  ) kind
), found AS (
  SELECT i.id, CASE a.grouped WHEN 'priority' THEN i.priority WHEN 'state_id' THEN i.state_id::text WHEN 'state' THEN i.state_id::text ELSE '' END AS grp,
    CASE WHEN :archived::boolean THEN -EXTRACT(EPOCH FROM i.updated_at) ELSE i.sort_order END AS place, i.sequence_id
  FROM asked a, issues i JOIN states s ON s.id = i.state_id
  WHERE i.project_id = :project::uuid
    AND CASE WHEN :archived::boolean THEN i.archived_at IS NOT NULL ELSE i.archived_at IS NULL AND NOT i.is_draft AND s.state_group <> 'triage' END
    AND (a.priorities IS NULL OR i.priority = ANY (a.priorities))
    AND (a.states IS NULL OR i.state_id::text = ANY (a.states))
    AND (a.state_groups IS NULL OR s.state_group = ANY (a.state_groups))
), ranked AS (
  SELECT f.*, ROW_NUMBER() OVER (PARTITION BY f.grp ORDER BY f.place, f.sequence_id DESC) AS n
  FROM found f, asked a
  WHERE a.grouped IS NULL OR NULLIF(:group_id::text, '') IS NULL OR f.grp = :group_id
), columns AS (
  -- Every state (or priority) is a column, empty ones too, unless one was asked for.
  SELECT :group_id::text AS grp FROM asked WHERE grouped IS NOT NULL AND NULLIF(:group_id::text, '') IS NOT NULL
  UNION ALL SELECT s.id::text FROM asked, states s
  WHERE grouped IN ('state_id', 'state') AND NULLIF(:group_id::text, '') IS NULL AND s.project_id = :project::uuid AND s.state_group <> 'triage'
  UNION ALL SELECT p.name FROM asked, unnest(ARRAY['urgent', 'high', 'medium', 'low', 'none']) p (name)
  WHERE grouped = 'priority' AND NULLIF(:group_id::text, '') IS NULL
), sizes AS (
  SELECT COALESCE(c.grp, r.grp) AS grp, COUNT(r.id) AS total
  FROM columns c FULL JOIN ranked r ON r.grp = c.grp GROUP BY 1
), pages AS (
  SELECT z.grp, z.total, a.size, a.page, z.total > (a.page + 1)::bigint * a.size AS more, a.page > 0 AND z.total > 0 AS less, (
    SELECT COALESCE(jsonb_agg(issue_card(i) ORDER BY r.n), '[]') FROM ranked r JOIN issues i ON i.id = r.id
    WHERE r.grp = z.grp AND r.n > a.page::bigint * a.size AND r.n <= (a.page + 1)::bigint * a.size
  ) AS results
  FROM sizes z, asked a
)
SELECT jsonb_build_object(
  'grouped_by', a.grouped, 'sub_grouped_by', NULL, 'extra_stats', NULL,
  'total_count', t.total, 'total_results', t.total, 'count', t.shown, 'total_pages', CEIL(t.longest::numeric / a.size),
  'next_page_results', t.more, 'prev_page_results', a.page > 0 AND t.total > 0,
  'next_cursor', a.size || ':' || (a.page + 1) || ':0', 'prev_cursor', a.size || ':' || (a.page - 1) || ':1',
  'results', CASE WHEN a.grouped IS NULL THEN t.list ELSE t.columns END
) AS page
FROM asked a, (
  SELECT COALESCE(SUM(p.total), 0) AS total, COALESCE(MAX(p.total), 0) AS longest, COALESCE(BOOL_OR(p.more), FALSE) AS more,
    COALESCE(SUM(jsonb_array_length(p.results)), 0) AS shown, COALESCE(jsonb_agg(p.results) -> 0, '[]') AS list,
    COALESCE(jsonb_object_agg(p.grp, jsonb_build_object('results', p.results, 'total_results', p.total, 'next_page_results', p.more, 'prev_page_results', p.less,
      'next_cursor', p.size || ':' || (p.page + 1) || ':0', 'prev_cursor', p.size || ':' || (p.page - 1) || ':1')), '{}') AS columns
  FROM pages p
) t
