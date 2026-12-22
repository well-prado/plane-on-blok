SELECT module_answer(m, :user::uuid) AS module
FROM modules m WHERE m.id::text = lower(:module) AND m.project_id = :project::uuid
