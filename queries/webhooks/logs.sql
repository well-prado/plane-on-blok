SELECT l.id, l.webhook_id, l.event_type, l.request_method, l.request_body, l.response_status, plane_time(l.created_at) AS created_at
FROM webhook_logs l JOIN webhooks w ON w.id = l.webhook_id
WHERE w.id::text = lower(:webhook) AND w.workspace_id = :workspace::uuid
ORDER BY l.created_at DESC LIMIT 50
