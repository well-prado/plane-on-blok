SELECT COUNT(*) FILTER (WHERE n.sender NOT LIKE '%mentioned%') AS total_unread_notifications_count,
  COUNT(*) FILTER (WHERE n.sender LIKE '%mentioned%') AS mention_unread_notifications_count
FROM notifications n
WHERE n.workspace_id = :workspace::uuid AND n.receiver_id = :user::uuid AND n.read_at IS NULL AND n.archived_at IS NULL
  AND (n.snoozed_till IS NULL OR n.snoozed_till <= NOW())
