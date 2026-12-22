SELECT l.id, l.module_id, l.title, l.url, l.created_by, plane_time(l.created_at) AS created_at
FROM module_links l JOIN modules m ON m.id = l.module_id
WHERE m.id::text = lower(:module) AND m.project_id = :project::uuid
ORDER BY l.created_at DESC
