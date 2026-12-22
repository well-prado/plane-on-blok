DELETE FROM modules WHERE id::text = lower(:module) AND project_id = :project::uuid
