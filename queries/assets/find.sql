-- One file by its id or name, for who sent it or is in its workspace; `workspace` (its id or slug)
-- and `project` narrow it to theirs, null to any.
SELECT a.id, a.workspace_id, a.project_id, a.issue_id, a.user_id, a.entity_type, a.filename, a.content_type, a.size_bytes, a.disk_path,
  a.is_uploaded, a.is_deleted, plane_time(a.created_at) AS created_at
FROM file_assets a LEFT JOIN workspaces w ON w.id = a.workspace_id
WHERE (a.id::text = lower(:asset) OR a.filename = :asset)
  AND (:workspace::text IS NULL OR w.id::text = lower(:workspace) OR w.slug = :workspace)
  AND (:project::text IS NULL OR a.project_id::text = lower(:project))
  AND (a.user_id = :user::uuid OR EXISTS (SELECT 1 FROM workspace_members m WHERE m.workspace_id = a.workspace_id AND m.user_id = :user::uuid))
ORDER BY a.id::text = lower(:asset) DESC, a.created_at DESC LIMIT 1
