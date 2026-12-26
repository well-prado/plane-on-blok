INSERT INTO email_changes (user_id, email, code_hash, expires_at) VALUES (:user::uuid, :email, :hash, NOW() + INTERVAL '15 minutes')
ON CONFLICT (user_id) DO UPDATE SET email = EXCLUDED.email, code_hash = EXCLUDED.code_hash, tries = 0, expires_at = EXCLUDED.expires_at
