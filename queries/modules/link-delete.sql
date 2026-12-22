DELETE FROM module_links l USING modules m
WHERE m.id = l.module_id AND l.id::text = lower(:link) AND m.id::text = lower(:module) AND m.project_id = :project::uuid
