-- No row when the person already followed it.
INSERT INTO issue_subscribers AS f (issue_id, user_id)
SELECT i.id, :user::uuid FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
ON CONFLICT DO NOTHING
RETURNING jsonb_build_object('issue', f.issue_id, 'subscriber', f.user_id) AS subscriber
