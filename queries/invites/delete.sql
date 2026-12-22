DELETE FROM workspace_invites WHERE id::text = lower(:invite) AND workspace_id = :workspace::uuid
