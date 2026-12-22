UPDATE modules m SET archived_at = CASE WHEN :archived::boolean THEN NOW() END WHERE m.id::text = lower(:module) AND m.project_id = :project::uuid
RETURNING plane_time(m.archived_at) AS archived_at
