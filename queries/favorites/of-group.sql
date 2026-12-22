SELECT COALESCE(jsonb_agg(favorite_answer(f) ORDER BY f.sequence DESC, f.created_at DESC), '[]') AS favorites
FROM user_favorites f WHERE f.workspace_id = :workspace::uuid AND f.user_id = :user::uuid AND f.parent_id::text = lower(:folder)
