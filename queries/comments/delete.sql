-- By its author, or an admin.
DELETE FROM issue_comments c WHERE c.id::text = lower(:comment) AND c.issue_id::text = lower(:issue) AND c.project_id = :project::uuid AND (c.actor_id = :user::uuid OR :role::int = 20)
