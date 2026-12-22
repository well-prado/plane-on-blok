SELECT invite_answer(i) AS invite FROM workspace_invites i WHERE i.id::text = lower(:invite) AND i.workspace_id = :workspace::uuid
