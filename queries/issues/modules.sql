SELECT COALESCE(jsonb_agg(module_answer(m, :user::uuid) ORDER BY m.sort_order, m.created_at DESC), '[]') AS modules
FROM module_issues x JOIN modules m ON m.id = x.module_id
WHERE x.issue_id::text = lower(:issue) AND m.project_id = :project::uuid
