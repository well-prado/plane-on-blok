UPDATE cycles SET archived_at = NOW() WHERE id::text = lower(:cycle) AND project_id = :project::uuid
