UPDATE workspace_invites i SET accepted = TRUE
FROM users u
WHERE u.id = :user::uuid AND lower(i.email) = lower(u.email) AND NOT i.accepted AND :body::jsonb -> 'invitations' ? i.id::text
