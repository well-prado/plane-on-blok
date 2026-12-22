-- A file of a workspace is for its members; one of no workspace (an avatar), for whoever is signed in.
-- `workspace` (its slug) and `project` narrow it to theirs, null to any.
SELECT a.id FROM file_assets a
WHERE a.id::text = lower(:asset) AND NOT a.is_deleted
  AND (:workspace::text IS NULL OR a.workspace_id = (SELECT w.id FROM workspaces w WHERE w.slug = :workspace))
  AND (:project::text IS NULL OR a.project_id::text = lower(:project))
  AND (a.workspace_id IS NULL OR EXISTS (SELECT 1 FROM workspace_members m WHERE m.workspace_id = a.workspace_id AND m.user_id = :user::uuid))
