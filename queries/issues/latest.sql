-- The 100 newest work items of a project, or of the whole workspace (`project` null).
SELECT COALESCE(jsonb_agg(issue_row(i) ORDER BY i.created_at DESC), '[]') AS issues, COUNT(*) AS total
FROM issues i
WHERE i.id IN (
  SELECT x.id FROM issues x
  WHERE x.workspace_id = :workspace::uuid AND (:project::text IS NULL OR x.project_id::text = :project) AND x.archived_at IS NULL AND NOT x.is_draft
  ORDER BY x.created_at DESC LIMIT 100
)
