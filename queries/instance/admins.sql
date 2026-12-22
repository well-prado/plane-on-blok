-- The instance's admins, or one of them.
SELECT u.id, u.id AS "user", user_answer(u) AS user_detail, 20 AS role, TRUE AS is_verified, plane_time(u.date_joined) AS created_at
FROM users u WHERE u.is_instance_admin AND (:only::text IS NULL OR u.id::text = :only)
ORDER BY u.date_joined
