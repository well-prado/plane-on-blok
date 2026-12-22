UPDATE cycles c SET archived_at = CASE WHEN :archived::boolean THEN NOW() END WHERE c.id::text = lower(:cycle) AND c.project_id = :project::uuid
RETURNING plane_time(c.archived_at) AS archived_at
