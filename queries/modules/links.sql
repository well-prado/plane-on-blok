SELECT COALESCE(jsonb_agg(module_link_answer(l) ORDER BY l.created_at DESC), '[]') AS links
FROM module_links l JOIN modules m ON m.id = l.module_id
WHERE m.id::text = lower(:module) AND m.project_id = :project::uuid
