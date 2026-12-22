SELECT COUNT(*) AS total_unread_notifications_count, 0 AS mention_unread_notifications_count FROM notifications n
WHERE n.workspace_id = :workspace::uuid AND n.receiver_id = :user::uuid AND n.read_at IS NULL AND n.archived_at IS NULL
