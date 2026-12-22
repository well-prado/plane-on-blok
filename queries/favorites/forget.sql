-- Everyone's favorite of a thing that is archived or deleted.
DELETE FROM user_favorites f WHERE f.workspace_id = :workspace::uuid AND f.entity_type = :kind AND f.entity_identifier::text = lower(:entity)
