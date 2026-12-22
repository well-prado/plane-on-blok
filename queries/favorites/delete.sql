DELETE FROM user_favorites WHERE id::text = lower(:favorite) AND workspace_id = :workspace::uuid AND user_id = :user::uuid
