-- The caller's email and stored password.
SELECT email, password_hash AS hash FROM users WHERE id = :user::uuid
