INSERT INTO issue_comments AS c (id, issue_id, project_id, workspace_id, actor_id, comment_html, comment_stripped, access)
SELECT gen_random_uuid(), i.id, i.project_id, i.workspace_id, :user::uuid, html, strip_tags(html), COALESCE(NULLIF(:body::jsonb ->> 'access', ''), 'INTERNAL')
FROM issues i, (SELECT COALESCE(NULLIF(:body::jsonb ->> 'comment_html', ''), '<p></p>') AS html) new
WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
RETURNING comment_answer(c) AS comment
