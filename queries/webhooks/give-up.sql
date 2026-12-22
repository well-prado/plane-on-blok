-- A receiver that failed six times in a row, over nine hours, is turned off, as the official Plane does; an admin turns it on again.
UPDATE webhooks w SET is_active = FALSE, updated_at = NOW()
FROM webhook_deliveries d WHERE d.id::text = :delivery AND w.id = d.webhook_id AND d.attempts >= 6
