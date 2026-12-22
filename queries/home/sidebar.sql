SELECT jsonb_object_agg(s.key, s.answer) AS entries
FROM workspace_members m, sidebar_entries(m.preferences) s WHERE m.workspace_id = :workspace::uuid AND m.user_id = :user::uuid
