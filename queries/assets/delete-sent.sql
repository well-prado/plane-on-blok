-- A person deletes a file they sent, by its id or its name.
UPDATE file_assets a SET is_deleted = TRUE
WHERE a.user_id = :user::uuid AND NOT a.is_deleted AND a.id = (
  SELECT f.id FROM file_assets f WHERE f.user_id = :user::uuid AND NOT f.is_deleted AND (f.id::text = lower(:asset) OR f.filename = :asset)
  ORDER BY f.id::text = lower(:asset) DESC, f.created_at DESC LIMIT 1)
