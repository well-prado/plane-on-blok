SELECT workspace_view_answer(m) AS view
FROM workspace_members m WHERE m.workspace_id = :workspace::uuid AND m.user_id = :user::uuid
