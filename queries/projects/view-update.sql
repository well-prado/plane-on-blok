UPDATE project_members m SET view_props = merge_view_props(m.view_props, :body::jsonb), updated_at = NOW()
WHERE m.project_id = :project::uuid AND m.user_id = :user::uuid
RETURNING project_view_answer(m) AS view
