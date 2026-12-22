-- What the caller created or is assigned to, most recently changed first.
SELECT COALESCE(jsonb_agg(issue_row(i) ORDER BY i.updated_at DESC), '[]') AS issues, COUNT(*) AS total
FROM issues i
WHERE i.id IN (
  SELECT m.id FROM issues m
  WHERE m.workspace_id = :workspace::uuid AND m.archived_at IS NULL AND NOT m.is_draft
    AND (m.created_by = :user::uuid OR EXISTS (SELECT 1 FROM issue_assignees a WHERE a.issue_id = m.id AND a.user_id = :user::uuid))
  ORDER BY m.updated_at DESC LIMIT 100
)
