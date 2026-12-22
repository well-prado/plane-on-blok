INSERT INTO workspace_members (id, workspace_id, user_id, role, view_props, default_props, issue_props)
VALUES (gen_random_uuid(), :workspace::uuid, :user::uuid, 20, default_view_props(), default_view_props(), default_view_props())
