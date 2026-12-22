DELETE FROM cycles WHERE id::text = lower(:cycle) AND project_id = :project::uuid
