WITH found AS (
  SELECT s, ROW_NUMBER() OVER (ORDER BY s.sort_order DESC, s.created_at DESC) AS n FROM stickies s
  WHERE s.workspace_id = :workspace::uuid AND s.owner_id = :user::uuid
    AND (COALESCE(:query::text, '') = '' OR strpos(lower(s.name || ' ' || strip_tags(s.description_html)), lower(:query::text)) > 0)
)
SELECT list_page((SELECT COALESCE(jsonb_agg(sticky_answer(f.s) ORDER BY f.n), '[]') FROM found f WHERE f.n > c.page::bigint * c.size AND f.n <= (c.page + 1)::bigint * c.size),
  (SELECT COUNT(*) FROM found), c.size, c.page) AS page
FROM list_cursor(:cursor, :per_page, 20) c
