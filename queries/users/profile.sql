SELECT profile_answer(p) AS profile FROM user_profiles p WHERE p.user_id = :user::uuid
