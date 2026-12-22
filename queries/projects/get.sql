SELECT project_for(p, :user::uuid, (SELECT m.role FROM workspace_members m WHERE m.workspace_id = p.workspace_id AND m.user_id = :user::uuid)) AS project FROM projects p WHERE p.id = :project::uuid
