INSERT INTO comment_reactions AS r (id, comment_id, actor_id, reaction)
SELECT gen_random_uuid(), c.id, :user::uuid, :reaction
FROM issue_comments c WHERE c.id::text = lower(:comment) AND c.project_id = :project::uuid
ON CONFLICT (comment_id, actor_id, reaction) DO UPDATE SET reaction = EXCLUDED.reaction
RETURNING comment_reaction_answer(r) AS reaction
