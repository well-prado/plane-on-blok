UPDATE users u SET
  first_name = COALESCE(new.body ->> 'first_name', u.first_name),
  last_name = COALESCE(new.body ->> 'last_name', u.last_name),
  display_name = COALESCE(new.body ->> 'display_name', u.display_name),
  user_timezone = COALESCE(new.body ->> 'user_timezone', u.user_timezone),
  avatar = COALESCE(edited_image(new.body, 'avatar_url', u.avatar), ''),
  cover_image = edited_image(new.body, 'cover_image_url', u.cover_image)
FROM (SELECT :body::jsonb AS body) new
WHERE u.id = :user::uuid
RETURNING user_answer(u) AS "user"
