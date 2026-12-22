UPDATE issues i SET archived_at = NOW() WHERE i.project_id = :project::uuid AND :body::jsonb -> 'issue_ids' ? i.id::text
