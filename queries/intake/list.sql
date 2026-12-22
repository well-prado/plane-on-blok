-- One page of a project's intake: the pending ones, or those of the statuses, priorities, labels, people
-- and days asked for. The cursor is "<per_page>:<page>:<is_prev>".
WITH asked AS (
  SELECT q, issue_filter_tree(q - 'status' - 'state' - 'order_by') AS tree, LEAST(1000, GREATEST(1, COALESCE(substring(q ->> 'per_page' FROM '^\d{1,4}$')::int, substring(q ->> 'cursor' FROM '^(\d{1,4}):')::int, 100))) AS size,
    COALESCE(substring(q ->> 'cursor' FROM '^\d+:(\d{1,6}):')::int, 0) AS page, COALESCE(NULLIF(q ->> 'order_by', ''), '-issue__created_at') AS sorted, string_to_array(COALESCE(NULLIF(q ->> 'status', ''), '-2'), ',') AS statuses
  FROM (SELECT :query::jsonb AS q) x
), found AS (
  SELECT n.id, ROW_NUMBER() OVER (ORDER BY CASE WHEN a.sorted LIKE '-%' THEN -v.place ELSE v.place END NULLS LAST, n.created_at DESC) AS n
  FROM asked a, intake_issues n JOIN issues i ON i.id = n.issue_id,
    LATERAL (SELECT CASE ltrim(a.sorted, '-') WHEN 'issue__updated_at' THEN EXTRACT(EPOCH FROM i.updated_at) WHEN 'issue__sequence_id' THEN i.sequence_id ELSE EXTRACT(EPOCH FROM i.created_at) END AS place) v
  WHERE n.project_id = :project::uuid AND (a.statuses && ARRAY['null'] OR n.status::text = ANY (a.statuses)) AND (a.tree IS NULL OR issue_passes(i, a.tree, 'UTC'))
    AND (:role::int > 5 OR n.created_by = :user::uuid OR (SELECT p.guest_view_all_features FROM projects p WHERE p.id = n.project_id))
)
SELECT jsonb_build_object('grouped_by', NULL, 'sub_grouped_by', NULL, 'extra_stats', NULL, 'total_count', t.total, 'total_results', t.total, 'total_pages', CEIL(t.total::numeric / a.size),
  'count', (SELECT COUNT(*) FROM found f WHERE f.n > a.page * a.size AND f.n <= (a.page + 1) * a.size), 'next_page_results', t.total > (a.page + 1) * a.size, 'prev_page_results', a.page > 0 AND t.total > 0,
  'next_cursor', a.size || ':' || (a.page + 1) || ':0', 'prev_cursor', a.size || ':' || (a.page - 1) || ':1',
  'results', (SELECT COALESCE(jsonb_agg(intake_answer(x) ORDER BY f.n), '[]') FROM found f JOIN intake_issues x ON x.id = f.id WHERE f.n > a.page * a.size AND f.n <= (a.page + 1) * a.size)) AS page
FROM asked a, (SELECT COUNT(*) AS total FROM found) t
