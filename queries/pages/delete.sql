DELETE FROM pages p WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid
