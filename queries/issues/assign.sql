-- Only members of the workspace can be assigned.
INSERT INTO issue_assignees (issue_id, user_id)
SELECT :issue::uuid, m.user_id FROM workspace_members m, (SELECT COALESCE(:body::jsonb -> 'assignee_ids', :body::jsonb -> 'assignees') AS ids) asked
WHERE m.workspace_id = :workspace::uuid AND jsonb_typeof(asked.ids) = 'array' AND asked.ids ? m.user_id::text
ON CONFLICT DO NOTHING
