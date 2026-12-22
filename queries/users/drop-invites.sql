DELETE FROM workspace_invites i USING users u WHERE u.id = :user::uuid AND lower(i.email) = lower(u.email)
