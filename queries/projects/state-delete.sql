DELETE FROM states WHERE id::text = lower(:state) AND project_id = :project::uuid
