INSERT INTO issue_links AS l (id, issue_id, project_id, workspace_id, title, url, created_by)
SELECT gen_random_uuid(), i.id, i.project_id, i.workspace_id, COALESCE(NULLIF(:body::jsonb ->> 'title', ''), :body::jsonb ->> 'url'), :body::jsonb ->> 'url', :user::uuid
FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
RETURNING row_answer(to_jsonb(l)) AS link
