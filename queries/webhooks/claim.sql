-- Takes a delivery that is due and says when it is next, should this attempt fail: after 1, 5, 30, 120 and 360 minutes.
-- The signature is Plane's: the hex HMAC-SHA256 of the body with the webhook's secret.
UPDATE webhook_deliveries d SET attempts = d.attempts + 1, body = COALESCE(d.body, webhook_body(d)),
  due_at = NOW() + (ARRAY[1, 5, 30, 120, 360, 360])[LEAST(d.attempts + 1, 6)] * INTERVAL '1 minute'
FROM webhooks w WHERE w.id = d.webhook_id AND d.id::text = :delivery AND d.due_at <= NOW()
RETURNING w.url, d.body, jsonb_build_object('Content-Type', 'application/json', 'User-Agent', 'Autopilot', 'X-Plane-Delivery', d.id,
  'X-Plane-Event', d.event, 'X-Plane-Signature', hmac_sha256_hex(d.body, w.secret_key)) AS headers
