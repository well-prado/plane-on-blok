-- One job per attempt: its id is taken once, so a sweep that runs again queues nothing twice.
SELECT d.id AS delivery, 'webhook:' || d.id || ':' || d.attempts AS job FROM webhook_deliveries d WHERE d.due_at <= NOW() ORDER BY d.due_at LIMIT 200
