UPDATE notifications n SET archived_at = NOW()
WHERE n.id::text = lower(:notification) AND n.workspace_id = :workspace::uuid AND n.receiver_id = :user::uuid
RETURNING n.id, plane_time(n.archived_at) AS archived_at
