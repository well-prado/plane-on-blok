UPDATE webhooks w SET secret_key = 'whsec_' || replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''), updated_at = NOW()
WHERE w.id::text = lower(:webhook) AND w.workspace_id = :workspace::uuid
RETURNING w.id, w.secret_key
