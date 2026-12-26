SELECT id FROM users WHERE email = lower(btrim(:email)) AND NOT is_bot
