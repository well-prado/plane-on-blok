DELETE FROM issue_votes v USING board_issues i
WHERE i.id = v.issue_id AND i.anchor = :anchor AND i.id = :issue::uuid AND i.is_votes_enabled AND v.actor_id = :actor::uuid
