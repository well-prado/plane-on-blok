-- Counts a try at the code of the caller's new address, while it works; five and it no longer does.
UPDATE email_changes SET tries = tries + 1
WHERE user_id = :user::uuid AND email = lower(btrim(:email)) AND expires_at > NOW() AND tries < 5
RETURNING code_hash, user_id || ':' || email AS context
