SELECT project_view_answer(m) AS view
FROM project_members m WHERE m.project_id = :project::uuid AND m.user_id = :user::uuid
