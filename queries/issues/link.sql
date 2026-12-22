SELECT l.url, l.id, l.url IS DISTINCT FROM COALESCE(NULLIF(:body::jsonb ->> 'url', ''), l.url) AS moved, link_answer(l) AS link
FROM issue_links l WHERE l.id::text = lower(:link) AND l.issue_id::text = lower(:issue) AND l.project_id = :project::uuid
