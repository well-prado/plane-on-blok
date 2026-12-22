INSERT INTO module_links AS l (id, module_id, title, url, created_by)
SELECT gen_random_uuid(), m.id, COALESCE(NULLIF(:body::jsonb ->> 'title', ''), NULLIF(:body::jsonb ->> 'url', ''), 'Link'),
  COALESCE(:body::jsonb ->> 'url', ''), :user::uuid
FROM modules m WHERE m.id::text = lower(:module) AND m.project_id = :project::uuid
RETURNING l.id, l.module_id, l.title, l.url, l.created_by, plane_time(l.created_at) AS created_at
