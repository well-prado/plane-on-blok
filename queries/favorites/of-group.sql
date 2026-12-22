SELECT COALESCE(jsonb_agg(to_jsonb(f) || jsonb_build_object('created_at', plane_time(f.created_at), 'updated_at', plane_time(f.updated_at))
  ORDER BY f.sequence, f.created_at), '[]') AS favorites
FROM user_favorites f
WHERE f.workspace_id = :workspace::uuid AND f.user_id = :user::uuid AND f.parent_id::text = lower(:folder)
