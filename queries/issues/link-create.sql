INSERT INTO issue_links AS l (id, issue_id, project_id, workspace_id, title, url, metadata, created_by)
SELECT gen_random_uuid(), i.id, i.project_id, i.workspace_id, COALESCE(body ->> 'title', ''), web_address(body ->> 'url'), COALESCE(NULLIF(body -> 'metadata', 'null'), '{}'), :user::uuid
FROM issues i, (SELECT :body::jsonb AS body) new WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
RETURNING link_answer(l) AS link
