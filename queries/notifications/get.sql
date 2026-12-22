SELECT notification_answer(n) AS notification FROM notifications n
WHERE n.id::text = lower(:notification) AND n.workspace_id = :workspace::uuid AND n.receiver_id = :user::uuid
