SELECT COALESCE(jsonb_agg(issue_row(i) ORDER BY i.created_at DESC), '[]') AS issues
FROM issues i
WHERE i.id IN (
  SELECT x.id FROM issues x
  WHERE x.workspace_id = :workspace::uuid AND x.created_by::text = lower(:author) AND x.archived_at IS NULL AND NOT x.is_draft
  ORDER BY x.created_at DESC LIMIT 100
)
