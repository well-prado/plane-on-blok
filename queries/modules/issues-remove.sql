DELETE FROM module_issues x USING modules m
WHERE m.id = x.module_id AND m.project_id = :project::uuid AND :modules::jsonb ? m.id::text AND :issues::jsonb ? x.issue_id::text
