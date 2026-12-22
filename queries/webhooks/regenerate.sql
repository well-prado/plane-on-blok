UPDATE webhooks w SET secret_key = 'plane_wh_' || replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''), updated_at = NOW()
WHERE w.id::text = lower(:webhook) AND w.workspace_id = :workspace::uuid
RETURNING webhook_answer(w) AS webhook
