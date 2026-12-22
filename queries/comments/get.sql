SELECT comment_answer(c) AS comment
FROM issue_comments c
WHERE c.id::text = lower(:comment) AND c.issue_id::text = lower(:issue) AND c.project_id = :project::uuid
