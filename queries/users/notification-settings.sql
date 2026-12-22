SELECT notification_settings_answer(p) AS settings FROM user_profiles p WHERE p.user_id = :user::uuid
UNION ALL SELECT default_notification_settings() || jsonb_build_object('id', NULL, 'user', :user::text, 'workspace', NULL, 'project', NULL)
WHERE NOT EXISTS (SELECT 1 FROM user_profiles p WHERE p.user_id = :user::uuid)
