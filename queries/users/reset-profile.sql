UPDATE user_profiles SET last_workspace_id = NULL, is_tour_completed = FALSE, updated_at = NOW() WHERE user_id = :user::uuid
