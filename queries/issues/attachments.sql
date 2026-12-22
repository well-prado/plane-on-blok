SELECT COALESCE(jsonb_agg(attachment_answer(a) ORDER BY a.created_at DESC), '[]') AS attachments
FROM issue_attachments a WHERE a.issue_id::text = lower(:issue) AND a.project_id = :project::uuid
