-- Always one row: the caller's favorite of this thing, or only its id (`cycle_id`, ..) when it is not one.
SELECT COALESCE((
  SELECT to_jsonb(f) || jsonb_build_object('created_at', plane_time(f.created_at), 'updated_at', plane_time(f.updated_at))
  FROM user_favorites f
  WHERE f.workspace_id = :workspace::uuid AND f.user_id = :user::uuid AND f.entity_type = :kind AND f.entity_identifier::text = lower(:entity)
  LIMIT 1
), jsonb_build_object(:kind || '_id', :entity::text)) AS favorite
