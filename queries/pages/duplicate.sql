INSERT INTO pages AS c (id, workspace_id, project_id, owned_by, created_by, updated_by, name, description_html, color, access, parent_id, logo_props, view_props)
SELECT gen_random_uuid(), p.workspace_id, p.project_id, :user::uuid, :user::uuid, :user::uuid, p.name || ' (Copy)', p.description_html, p.color, p.access, p.parent_id, p.logo_props, p.view_props
FROM pages p WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid AND can_see(p, :user::uuid)
RETURNING page_detail(c, :user::uuid) AS page
