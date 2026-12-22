INSERT INTO project_members (id, workspace_id, project_id, user_id, role, view_props, default_props)
SELECT gen_random_uuid(), p.workspace_id, p.id, :user::uuid, :role::int, default_view_props(), default_view_props()
FROM projects p WHERE p.workspace_id = :workspace::uuid AND :projects::jsonb ? p.id::text
ON CONFLICT (project_id, user_id) DO NOTHING
