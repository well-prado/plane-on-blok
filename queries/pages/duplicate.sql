INSERT INTO pages (id, workspace_id, project_id, owned_by, created_by, name, description_html, color, access)
SELECT gen_random_uuid(), p.workspace_id, p.project_id, :user::uuid, :user::uuid, p.name || ' (Copy)', p.description_html, p.color, p.access
FROM pages p WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid
RETURNING id, name
