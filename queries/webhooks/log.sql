-- What the receiver answered, or why it did not: `error` reads "HTTP 500" when it answered with a failure.
INSERT INTO webhook_logs (id, webhook_id, event_type, request_method, request_headers, request_body, response_status, response_headers, response_body, retry_count)
SELECT gen_random_uuid(), d.webhook_id, d.event, 'POST', :headers::jsonb, d.body, COALESCE(:status::int, substring(:error::text FROM '^HTTP (\d{3})')::int, 500),
  COALESCE(:answered::jsonb, '{}'), left(COALESCE(:error::text, :response::jsonb #>> '{}', ''), 10000), d.attempts - 1
FROM webhook_deliveries d WHERE d.id::text = :delivery
