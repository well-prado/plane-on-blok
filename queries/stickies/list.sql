SELECT COALESCE(jsonb_agg(to_jsonb(s) || jsonb_build_object('created_at', plane_time(s.created_at), 'updated_at', plane_time(s.updated_at))
  ORDER BY s.sort_order, s.created_at), '[]') AS stickies, COUNT(*) AS total
FROM stickies s WHERE s.workspace_id = :workspace::uuid AND s.owner_id = :user::uuid
