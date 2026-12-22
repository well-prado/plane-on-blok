SELECT EXISTS (SELECT 1 FROM users u WHERE u.id = :user::uuid AND u.is_instance_admin) AS admin
