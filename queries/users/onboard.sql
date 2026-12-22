UPDATE user_profiles SET is_onboarded = TRUE, updated_at = NOW() WHERE user_id = :user::uuid
