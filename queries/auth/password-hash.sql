-- The stored password of the caller.
SELECT password_hash AS hash FROM users WHERE id = :user::uuid
