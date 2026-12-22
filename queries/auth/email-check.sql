SELECT EXISTS (SELECT 1 FROM users WHERE email = lower(btrim(:email))) AS existing
