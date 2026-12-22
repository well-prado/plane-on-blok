SELECT COALESCE(jsonb_agg(row_answer(to_jsonb(l)) || jsonb_build_object('webhook', l.webhook_id, 'response_status', l.response_status::text) ORDER BY l.created_at DESC), '[]') AS logs
FROM (SELECT l.* FROM webhook_logs l JOIN webhooks w ON w.id = l.webhook_id
  WHERE w.id::text = lower(:webhook) AND w.workspace_id = :workspace::uuid ORDER BY l.created_at DESC LIMIT 50) l
