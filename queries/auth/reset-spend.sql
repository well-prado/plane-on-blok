DELETE FROM password_resets WHERE token_hash = :hash AND expires_at > NOW()
