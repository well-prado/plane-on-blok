UPDATE issues i SET archived_at = NOW(), updated_by = :user::uuid WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid RETURNING to_char(i.archived_at, 'YYYY-MM-DD') AS archived_at
