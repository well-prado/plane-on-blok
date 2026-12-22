-- A member of the workspace who opens a project becomes a member of it, with the role they have there.
-- It goes on top of their list of projects.
INSERT INTO project_members (id, workspace_id, project_id, user_id, role, sort_order, view_props, default_props)
SELECT gen_random_uuid(), :workspace::uuid, :project::uuid, :user::uuid, :role::int,
  COALESCE((SELECT MIN(m.sort_order) - 10000 FROM project_members m WHERE m.workspace_id = :workspace::uuid AND m.user_id = :user::uuid), 65535), default_view_props(), default_view_props()
ON CONFLICT (project_id, user_id) DO NOTHING
