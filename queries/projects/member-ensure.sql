-- A member of the workspace who opens a project becomes a member of it, with the role they have there.
INSERT INTO project_members (id, workspace_id, project_id, user_id, role, view_props, default_props)
VALUES (gen_random_uuid(), :workspace::uuid, :project::uuid, :user::uuid, :role::int, default_view_props(), default_view_props())
ON CONFLICT (project_id, user_id) DO NOTHING
