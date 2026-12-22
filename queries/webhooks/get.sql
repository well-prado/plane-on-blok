SELECT webhook_answer(w) - 'secret_key' AS webhook FROM webhooks w WHERE w.id::text = lower(:webhook) AND w.workspace_id = :workspace::uuid
