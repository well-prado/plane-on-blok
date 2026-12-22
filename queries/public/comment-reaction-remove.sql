DELETE FROM comment_reactions r USING board_comments b
WHERE b.id = r.comment_id AND b.anchor = :anchor AND b.id = :comment::uuid AND b.is_reactions_enabled
  AND r.actor_id = :actor::uuid AND r.reaction = :reaction
