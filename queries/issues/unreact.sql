DELETE FROM issue_reactions r USING issues i
WHERE i.id = r.issue_id AND i.id::text = lower(:issue) AND i.project_id = :project::uuid AND r.actor_id = :user::uuid AND r.reaction = :reaction
