-- The text a version kept.
UPDATE pages p SET description_html = v.description_html, updated_by = :user::uuid, updated_at = NOW()
FROM page_versions v WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid AND v.page_id = p.id AND v.id::text = lower(:version)
RETURNING p.id
