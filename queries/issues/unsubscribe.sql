DELETE FROM issue_subscribers f USING issues i
WHERE i.id = f.issue_id AND i.id::text = lower(:issue) AND i.project_id = :project::uuid AND f.user_id = :user::uuid
