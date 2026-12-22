INSERT INTO issue_reactions (id, issue_id, actor_id, reaction)
SELECT gen_random_uuid(), i.id, :actor::uuid, :reaction FROM board_issues i
WHERE i.anchor = :anchor AND i.id = :issue::uuid AND i.is_reactions_enabled
ON CONFLICT (issue_id, actor_id, reaction) DO UPDATE SET reaction = EXCLUDED.reaction
RETURNING id, issue_id AS issue, actor_id AS actor, reaction, created_at
