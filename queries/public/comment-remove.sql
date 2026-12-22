DELETE FROM issue_comments c USING board_comments b
WHERE b.id = c.id AND b.anchor = :anchor AND b.issue_id = :issue::uuid AND c.id = :comment::uuid AND c.actor_id = :actor::uuid
