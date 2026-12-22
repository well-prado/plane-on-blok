UPDATE module_links l SET title = COALESCE(:body::jsonb ->> 'title', l.title), url = COALESCE(:url::text, l.url),
  metadata = edited_object(:body::jsonb, 'metadata', l.metadata), updated_by = :user::uuid, updated_at = NOW()
FROM modules m
WHERE m.id = l.module_id AND l.id::text = lower(:link) AND m.id::text = lower(:module) AND m.project_id = :project::uuid
RETURNING module_link_answer(l) AS link
