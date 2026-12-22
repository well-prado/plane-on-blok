-- A person's own avatar or cover, sent outside any workspace.
UPDATE file_assets a SET is_deleted = TRUE
WHERE a.id::text = lower(:asset) AND a.workspace_id IS NULL AND a.user_id = :user::uuid AND NOT a.is_deleted
