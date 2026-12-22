-- An uploaded avatar or cover becomes its person's.
UPDATE users u SET
  avatar = CASE a.entity_type WHEN 'USER_AVATAR' THEN image_address(a.id) ELSE u.avatar END,
  cover_image = CASE a.entity_type WHEN 'USER_COVER' THEN image_address(a.id) ELSE u.cover_image END
FROM file_assets a WHERE a.id = :asset::uuid AND u.id = a.user_id
