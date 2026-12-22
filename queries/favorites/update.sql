-- The name, the place and the folder (one of the caller's, or null for none); no row when that folder is not there.
UPDATE user_favorites f SET name = COALESCE(new.body ->> 'name', f.name), sequence = COALESCE((new.body ->> 'sequence')::float8, f.sequence),
  parent_id = CASE WHEN new.body ? 'parent' THEN (new.body ->> 'parent')::uuid ELSE f.parent_id END, updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE f.id::text = lower(:favorite) AND f.workspace_id = :workspace::uuid AND f.user_id = :user::uuid
  AND (new.body ->> 'parent' IS NULL OR EXISTS (
    SELECT 1 FROM user_favorites p WHERE p.id::text = lower(new.body ->> 'parent') AND p.is_folder AND p.user_id = f.user_id AND p.workspace_id = f.workspace_id AND p.id <> f.id))
RETURNING favorite_answer(f) AS favorite
