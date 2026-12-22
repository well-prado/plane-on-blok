SELECT COALESCE(jsonb_agg(public_comment(c, :viewer::uuid) ORDER BY c.created_at), '[]') AS comments
FROM issue_comments c JOIN board_comments b ON b.id = c.id AND b.anchor = :anchor
WHERE c.issue_id = :issue::uuid
