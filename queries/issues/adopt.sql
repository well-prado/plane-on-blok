-- Puts work items under a parent; one that is its parent, or above it, can't go below it.
WITH RECURSIVE above AS (
  SELECT i.id, i.parent_id FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
  UNION SELECT p.id, p.parent_id FROM above a JOIN issues p ON p.id = a.parent_id
)
UPDATE issues x SET parent_id = parent.id, updated_by = :user::uuid, updated_at = NOW()
FROM issues parent
WHERE parent.id::text = lower(:issue) AND parent.project_id = :project::uuid AND x.workspace_id = parent.workspace_id
  AND :body::jsonb -> 'sub_issue_ids' ? x.id::text AND x.id NOT IN (SELECT a.id FROM above a)
