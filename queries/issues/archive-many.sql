UPDATE issues i SET archived_at = NOW(), updated_by = :user::uuid WHERE i.project_id = :project::uuid AND i.archived_at IS NULL AND :body::jsonb -> 'issue_ids' ? i.id::text
