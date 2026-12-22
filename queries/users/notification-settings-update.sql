UPDATE user_profiles p SET notifications = p.notifications || known_settings(:body::jsonb, default_notification_settings()), updated_at = NOW()
WHERE p.user_id = :user::uuid RETURNING notification_settings_answer(p) AS settings
