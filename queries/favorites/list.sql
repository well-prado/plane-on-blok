SELECT f.id, f.workspace_id, f.user_id, f.entity_type, f.entity_identifier, f.name, f.is_folder, f.parent_id, f.sequence,
  plane_time(f.created_at) AS created_at, plane_time(f.updated_at) AS updated_at
FROM user_favorites f WHERE f.workspace_id = :workspace::uuid AND f.user_id = :user::uuid
ORDER BY f.sequence, f.created_at
