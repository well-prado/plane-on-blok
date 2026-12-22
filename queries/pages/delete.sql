DELETE FROM pages WHERE id::text = lower(:page) AND project_id = :project::uuid
