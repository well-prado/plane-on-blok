-- Its author, or an admin.
UPDATE issue_comments c SET comment_html = COALESCE(body ->> 'comment_html', c.comment_html), comment_stripped = COALESCE(strip_tags(body ->> 'comment_html'), c.comment_stripped),
  access = COALESCE(NULLIF(body ->> 'access', ''), c.access), edited_at = CASE WHEN body ->> 'comment_html' <> c.comment_html THEN NOW() ELSE c.edited_at END, updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE c.id::text = lower(:comment) AND c.issue_id::text = lower(:issue) AND c.project_id = :project::uuid AND (c.actor_id = :user::uuid OR :role::int = 20)
RETURNING comment_answer(c) AS comment
