UPDATE notifications n SET read_at = COALESCE(n.read_at, NOW())
WHERE n.id::text = lower(:notification) AND n.workspace_id = :workspace::uuid AND n.receiver_id = :user::uuid
RETURNING n.id, plane_time(n.read_at) AS read_at
