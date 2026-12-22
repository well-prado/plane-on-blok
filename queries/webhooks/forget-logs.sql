DELETE FROM webhook_logs WHERE created_at < NOW() - INTERVAL '30 days'
