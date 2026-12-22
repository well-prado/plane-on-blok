DELETE FROM issues WHERE id::text = lower(:issue) AND project_id = :project::uuid
