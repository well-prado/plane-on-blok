UPDATE users u SET email = lower(btrim(:email)), is_email_verified = TRUE WHERE u.id = :user::uuid RETURNING user_answer(u) AS "user"
