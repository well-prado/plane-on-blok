-- By its own id or by its work item's. A guest may change only what they sent, and only its words.
SELECT n.id, n.issue_id, i.state_id, n.created_by = :user::uuid AS mine,
  CASE WHEN :role::int > 5 THEN edit.issue ELSE jsonb_strip_nulls(jsonb_build_object('name', edit.issue -> 'name', 'description_html', edit.issue -> 'description_html')) END AS edit
FROM intake_issues n JOIN issues i ON i.id = n.issue_id, (SELECT COALESCE(NULLIF(:body::jsonb -> 'issue', 'null'), '{}') AS issue) edit
WHERE (n.id::text = lower(:item) OR n.issue_id::text = lower(:item)) AND n.project_id = :project::uuid
