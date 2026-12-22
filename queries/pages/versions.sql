SELECT v.id, v.page_id, v.description_html, v.owned_by, plane_time(v.created_at) AS created_at
FROM page_versions v JOIN pages p ON p.id = v.page_id
WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid
ORDER BY v.created_at DESC LIMIT 30
