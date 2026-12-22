SELECT attachment_answer(a) AS attachment
FROM issue_attachments a WHERE a.id::text = lower(:attachment) AND a.issue_id::text = lower(:issue) AND a.project_id = :project::uuid
