UPDATE issue_comments c SET comment_html = editor_images(:html), comment_stripped = :stripped, updated_at = NOW()
FROM board_comments b
WHERE b.id = c.id AND b.anchor = :anchor AND b.issue_id = :issue::uuid AND c.id = :comment::uuid AND c.actor_id = :actor::uuid
RETURNING public_comment(c, :actor::uuid) AS comment
