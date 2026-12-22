INSERT INTO module_links AS l (id, module_id, title, url, metadata, created_by, updated_by)
SELECT gen_random_uuid(), m.id, COALESCE(NULLIF(:body::jsonb ->> 'title', ''), :url), :url, edited_object(:body::jsonb, 'metadata', '{}'), :user::uuid, :user::uuid
FROM modules m WHERE m.id::text = lower(:module) AND m.project_id = :project::uuid
RETURNING module_link_answer(l) AS link
