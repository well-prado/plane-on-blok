INSERT INTO comment_reactions (id, comment_id, actor_id, reaction)
SELECT gen_random_uuid(), b.id, :actor::uuid, :reaction FROM board_comments b
WHERE b.anchor = :anchor AND b.id = :comment::uuid AND b.is_reactions_enabled
ON CONFLICT (comment_id, actor_id, reaction) DO UPDATE SET reaction = EXCLUDED.reaction
RETURNING id, comment_id AS comment, actor_id AS actor, reaction, created_at
