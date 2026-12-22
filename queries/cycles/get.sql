SELECT cycle_answer(c) AS cycle
FROM cycles c WHERE c.id::text = lower(:cycle) AND c.project_id = :project::uuid
