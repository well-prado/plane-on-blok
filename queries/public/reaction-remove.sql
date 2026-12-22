DELETE FROM issue_reactions r USING board_issues i
WHERE i.id = r.issue_id AND i.anchor = :anchor AND i.id = :issue::uuid AND i.is_reactions_enabled
  AND r.actor_id = :actor::uuid AND r.reaction = :reaction
