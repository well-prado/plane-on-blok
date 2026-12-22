-- Only members of the workspace can be assigned. A new work item (`created`) that names nobody goes to
-- whom the project says.
INSERT INTO issue_assignees (issue_id, user_id)
SELECT i.id, m.user_id
FROM issues i JOIN projects p ON p.id = i.project_id JOIN workspace_members m ON m.workspace_id = i.workspace_id,
  (SELECT COALESCE(:body::jsonb -> 'assignee_ids', :body::jsonb -> 'assignees') AS ids) asked
WHERE i.id = :issue::uuid AND CASE WHEN jsonb_typeof(asked.ids) = 'array' AND asked.ids <> '[]' THEN asked.ids ? m.user_id::text
  ELSE :created::boolean AND m.user_id = p.default_assignee END
ON CONFLICT DO NOTHING
