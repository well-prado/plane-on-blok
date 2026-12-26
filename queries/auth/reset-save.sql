-- A new link for someone; the one they had stops working.
INSERT INTO password_resets (user_id, token_hash, expires_at) VALUES (:user::uuid, :hash, NOW() + INTERVAL '1 hour')
ON CONFLICT (user_id) DO UPDATE SET token_hash = EXCLUDED.token_hash, expires_at = EXCLUDED.expires_at
