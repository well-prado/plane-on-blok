-- One page of the caller's drafts, the newest first; the cursor is "<per_page>:<page>:<is_prev>".
WITH asked AS (
  SELECT LEAST(1000, GREATEST(1, COALESCE(substring(q ->> 'per_page' FROM '^\d{1,4}$')::int, substring(q ->> 'cursor' FROM '^(\d{1,4}):')::int, 100))) AS size, COALESCE(substring(q ->> 'cursor' FROM '^\d+:(\d{1,6}):')::int, 0) AS page
  FROM (SELECT :query::jsonb AS q) x
), found AS (
  SELECT i.id, ROW_NUMBER() OVER (ORDER BY i.created_at DESC) AS n FROM issues i WHERE i.workspace_id = :workspace::uuid AND i.is_draft AND i.created_by = :user::uuid
)
SELECT jsonb_build_object('grouped_by', NULL, 'sub_grouped_by', NULL, 'extra_stats', NULL, 'total_count', t.total, 'total_results', t.total, 'total_pages', CEIL(t.total::numeric / a.size),
  'count', (SELECT COUNT(*) FROM found f WHERE f.n > a.page * a.size AND f.n <= (a.page + 1) * a.size), 'next_page_results', t.total > (a.page + 1) * a.size, 'prev_page_results', a.page > 0 AND t.total > 0,
  'next_cursor', a.size || ':' || (a.page + 1) || ':0', 'prev_cursor', a.size || ':' || (a.page - 1) || ':1',
  'results', (SELECT COALESCE(jsonb_agg(draft_answer(i) ORDER BY f.n), '[]') FROM found f JOIN issues i ON i.id = f.id WHERE f.n > a.page * a.size AND f.n <= (a.page + 1) * a.size)) AS page
FROM asked a, (SELECT COUNT(*) AS total FROM found) t
