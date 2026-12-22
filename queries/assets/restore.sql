-- Only for a workspace member who may write; the file is found by its id or name in that workspace.
UPDATE file_assets a SET is_deleted = FALSE
FROM workspaces w JOIN workspace_members m ON m.workspace_id = w.id AND m.user_id = :user::uuid AND m.role >= 15
WHERE a.workspace_id = w.id AND (w.id::text = lower(:workspace) OR w.slug = :workspace)
  AND (a.id::text = lower(:asset) OR a.filename = :asset)
