-- Invites sent to the caller's email that they have not accepted yet.
SELECT COALESCE(jsonb_agg(invite_answer(i) ORDER BY i.created_at DESC), '[]') AS invites
FROM users u JOIN workspace_invites i ON lower(i.email) = lower(u.email)
WHERE u.id = :user::uuid AND NOT i.accepted
