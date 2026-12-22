INSERT INTO instance_configurations (key, value, updated_at)
SELECT key, COALESCE(value, ''), NOW() FROM jsonb_each_text(:settings::jsonb)
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = NOW()
