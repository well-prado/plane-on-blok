DELETE FROM user_favorites f
WHERE f.workspace_id = :workspace::uuid AND f.user_id = :user::uuid AND f.entity_type = :kind AND f.entity_identifier::text = lower(:entity)
