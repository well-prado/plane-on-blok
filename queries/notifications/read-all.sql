UPDATE notifications SET read_at = NOW() WHERE workspace_id = :workspace::uuid AND receiver_id = :user::uuid AND read_at IS NULL
