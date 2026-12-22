-- By its own id or by its work item's.
SELECT intake_answer(n) AS item FROM intake_issues n
WHERE (n.id::text = lower(:item) OR n.issue_id::text = lower(:item)) AND n.project_id = :project::uuid
