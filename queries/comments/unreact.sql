DELETE FROM comment_reactions r USING issue_comments c
WHERE c.id = r.comment_id AND c.id::text = lower(:comment) AND c.project_id = :project::uuid AND r.actor_id = :user::uuid AND r.reaction = :reaction
