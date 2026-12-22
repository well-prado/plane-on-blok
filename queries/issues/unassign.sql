-- Whoever the edit no longer names; nobody when it names no list.
DELETE FROM issue_assignees a USING (SELECT COALESCE(:body::jsonb -> 'assignee_ids', :body::jsonb -> 'assignees') AS ids) asked
WHERE a.issue_id = :issue::uuid AND jsonb_typeof(asked.ids) = 'array' AND NOT asked.ids ? a.user_id::text
