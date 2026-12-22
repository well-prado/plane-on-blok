SELECT module_answer(m) AS module
FROM modules m WHERE m.id::text = lower(:module) AND m.project_id = :project::uuid
