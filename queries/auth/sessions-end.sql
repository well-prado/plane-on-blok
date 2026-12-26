-- Forgets the open sessions of someone and says which they were, for jwt/revoke@1.
DELETE FROM user_sessions WHERE user_id = :user::uuid RETURNING id, floor(extract(epoch FROM expires_at))::bigint AS expires
