SELECT p.id, p.name, p.description_html, plane_time(p.updated_at) AS updated_at
FROM pages p WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid
