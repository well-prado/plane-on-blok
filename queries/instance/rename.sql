-- An edit without a name keeps the one it has.
INSERT INTO instance_configurations (key, value, updated_at)
SELECT 'INSTANCE_NAME', :name::text, NOW() WHERE NULLIF(:name::text, '') IS NOT NULL
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = NOW()
