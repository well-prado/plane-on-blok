UPDATE workspace_members m SET view_props = merge_view_props(m.view_props, :body::jsonb), updated_at = NOW()
WHERE m.workspace_id = :workspace::uuid AND m.user_id = :user::uuid
RETURNING workspace_view_answer(m) AS view
