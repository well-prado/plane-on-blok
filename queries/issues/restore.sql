UPDATE issues i SET archived_at = NULL, updated_by = :user::uuid WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid AND i.archived_at IS NOT NULL
