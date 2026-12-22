SELECT t.id, t.user_id AS "user", t.label, t.description, t.is_active, plane_time(t.created_at) AS created_at, plane_time(t.expired_at) AS expired_at
FROM api_tokens t WHERE t.id::text = lower(:token) AND t.user_id = :user::uuid
