DELETE FROM webhooks WHERE id::text = lower(:webhook) AND workspace_id = :workspace::uuid
