DELETE FROM issue_links WHERE id::text = lower(:link) AND issue_id::text = lower(:issue) AND project_id = :project::uuid
