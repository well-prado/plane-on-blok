DELETE FROM cycle_issues x USING cycles c
WHERE c.id = x.cycle_id AND c.id::text = lower(:cycle) AND c.project_id = :project::uuid AND x.issue_id::text = lower(:issue)
