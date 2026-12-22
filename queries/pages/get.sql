SELECT page_answer(p) AS page, p.is_locked FROM pages p WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid
