UPDATE workspace_invites i SET role = :role::int, updated_at = NOW()
WHERE i.id::text = lower(:invite) AND i.workspace_id = :workspace::uuid AND NOT i.accepted
RETURNING invite_answer(i) AS invite
