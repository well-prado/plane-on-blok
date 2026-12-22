-- One page of the board. With group_by, a page of each state (every state is there, empty or not);
-- the cursor is "per_page:page:offset", as Plane writes it.
WITH page AS (
  SELECT :per_page::int AS size, split_part(:cursor, ':', 2)::int AS n
), board AS (
  SELECT b.anchor, b.project_id FROM deploy_boards b JOIN projects p ON p.id = b.project_id AND p.archived_at IS NULL WHERE b.anchor = :anchor
), matched AS (
  SELECT i.id, i.state_id,
    ROW_NUMBER() OVER (PARTITION BY CASE WHEN :group_by::text IS NOT NULL THEN i.state_id END ORDER BY i.created_at DESC, i.sequence_id DESC) AS place
  FROM board_issues i
  WHERE i.anchor = :anchor
    AND (:state::text IS NULL OR i.state_id::text = ANY (string_to_array(:state, ',')))
    AND (:priority::text IS NULL OR i.priority = ANY (string_to_array(:priority, ',')))
    AND (:labels::text IS NULL OR EXISTS (
      SELECT 1 FROM issue_labels l WHERE l.issue_id = i.id AND l.label_id::text = ANY (string_to_array(:labels, ','))))
), shown AS (
  SELECT m.state_id, m.place, public_issue(i) AS issue
  FROM matched m JOIN board_issues i ON i.id = m.id AND i.anchor = :anchor, page
  WHERE m.place > page.size * page.n AND m.place <= page.size * (page.n + 1)
), totals AS (
  SELECT (SELECT COUNT(*) FROM matched) AS total, (SELECT COUNT(*) FROM shown) AS shown, (SELECT COALESCE(MAX(place), 0) FROM matched) AS longest
)
SELECT jsonb_build_object(
  'grouped_by', :group_by::text,
  'sub_grouped_by', NULL,
  'total_count', t.total,
  'count', t.shown,
  'total_pages', CEIL(t.longest::numeric / page.size),
  'next_cursor', page.size || ':' || (page.n + 1) || ':0',
  'prev_cursor', page.size || ':' || (page.n - 1) || ':1',
  'next_page_results', t.longest > page.size * (page.n + 1),
  'prev_page_results', page.n > 0,
  'extra_stats', NULL,
  'results', CASE WHEN :group_by::text IS NULL
    THEN (SELECT COALESCE(jsonb_agg(issue ORDER BY place), '[]') FROM shown)
    ELSE (SELECT COALESCE(jsonb_object_agg(s.id, jsonb_build_object(
            'results', (SELECT COALESCE(jsonb_agg(issue ORDER BY place), '[]') FROM shown WHERE shown.state_id = s.id),
            'total_results', (SELECT COUNT(*) FROM matched WHERE matched.state_id = s.id))), '{}')
          FROM states s WHERE s.project_id = board.project_id AND s.state_group <> 'triage')
    END
) AS page
FROM board, page, totals t
