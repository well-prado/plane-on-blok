SELECT
  (SELECT COUNT(*) FROM issue_assignees a JOIN issues i ON i.id = a.issue_id
   WHERE i.workspace_id = :workspace::uuid AND a.user_id::text = lower(:person) AND i.archived_at IS NULL AND NOT i.is_draft) AS assigned,
  (SELECT COUNT(*) FROM issues i WHERE i.workspace_id = :workspace::uuid AND i.created_by::text = lower(:person) AND i.archived_at IS NULL AND NOT i.is_draft) AS created
