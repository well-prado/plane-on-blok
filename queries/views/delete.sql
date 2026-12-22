DELETE FROM issue_views WHERE id::text = lower(:view) AND project_id = :project::uuid
