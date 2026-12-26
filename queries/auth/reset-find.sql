-- Whose link this is while it works, whether to go on, and the page to show next: the sign-in, or the form again with
-- Plane's code for what was wrong (5125 the link, 5021 the password), which keeps the link for another try.
SELECT r.user_id AS "user", r.user_id IS NOT NULL AND asked.strong AS go,
  CASE WHEN r.user_id IS NULL THEN '/accounts/reset-password?error_code=5125'
    WHEN NOT asked.strong THEN '/accounts/reset-password?error_code=5021&uidb64=' || r.user_id || '&token=' || asked.token
    ELSE '/' END AS next
FROM (SELECT :strong::boolean AS strong, :token::text AS token) asked
LEFT JOIN password_resets r ON r.token_hash = :hash AND r.user_id::text = lower(:user) AND r.expires_at > NOW()
