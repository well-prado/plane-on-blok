-- One row whether or not the caller already followed the work item; none when the project has no such one.
INSERT INTO issue_subscribers (issue_id, user_id)
SELECT i.id, :user::uuid FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
ON CONFLICT (issue_id, user_id) DO UPDATE SET user_id = EXCLUDED.user_id
