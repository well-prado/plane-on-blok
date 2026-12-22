UPDATE user_profiles SET is_tour_completed = TRUE, updated_at = NOW() WHERE user_id = :user::uuid
