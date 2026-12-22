-- What a person did, everywhere or in one workspace (`workspace` null for everywhere), where the caller may read.
WITH found AS (
  SELECT a, ROW_NUMBER() OVER (ORDER BY a.created_at DESC, a.id) AS n FROM issue_activities a
  WHERE a.actor_id::text = lower(:person) AND (:workspace::text IS NULL OR a.workspace_id::text = :workspace)
    AND COALESCE(a.field, '') NOT IN ('comment', 'vote', 'reaction', 'draft')
    AND a.project_id IN (SELECT open_projects(m.workspace_id, m.user_id) FROM workspace_members m WHERE m.user_id = :user::uuid)
)
SELECT list_page((SELECT COALESCE(jsonb_agg(activity_line(f.a) ORDER BY f.n), '[]') FROM found f WHERE f.n > c.page::bigint * c.size AND f.n <= (c.page + 1)::bigint * c.size),
  (SELECT COUNT(*) FROM found), c.size, c.page) AS page
FROM list_cursor(:cursor, :per_page, 100) c
