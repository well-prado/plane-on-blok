SELECT to_jsonb(c) || jsonb_build_object('created_at', plane_time(c.created_at), 'updated_at', plane_time(c.updated_at)) AS comment
FROM issue_comments c
WHERE c.id::text = lower(:comment) AND c.issue_id::text = lower(:issue) AND c.project_id = :project::uuid
