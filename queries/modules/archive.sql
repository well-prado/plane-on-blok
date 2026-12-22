UPDATE modules SET archived_at = NOW() WHERE id::text = lower(:module) AND project_id = :project::uuid
