-- Without the secret: it is shown when the webhook is made and when it is regenerated.
SELECT COALESCE(jsonb_agg(row_answer(to_jsonb(w)) - 'secret_key' ORDER BY w.created_at DESC), '[]') AS webhooks FROM webhooks w WHERE w.workspace_id = :workspace::uuid
