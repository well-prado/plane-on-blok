INSERT INTO user_profiles (id, user_id) VALUES (gen_random_uuid(), :user::uuid) ON CONFLICT (user_id) DO NOTHING
