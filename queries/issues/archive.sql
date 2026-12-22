UPDATE issues i SET archived_at = NOW() WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid RETURNING plane_time(i.archived_at) AS archived_at
