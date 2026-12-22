SELECT user_answer(u) AS "user", u.is_instance_admin FROM users u WHERE u.id = :user::uuid
