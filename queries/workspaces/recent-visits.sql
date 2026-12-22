SELECT COALESCE(jsonb_agg(jsonb_build_object('id', v.id, 'entity_name', v.entity_name, 'entity_identifier', v.entity_identifier,
  'entity_data', visited(v), 'visited_at', plane_time(v.visited_at)) ORDER BY v.visited_at DESC), '[]') AS visits
FROM (
  SELECT * FROM recent_visits
  WHERE workspace_id = :workspace::uuid AND user_id = :user::uuid AND entity_name IN ('issue', 'page', 'project')
    AND (COALESCE(:entity::text, '') = '' OR entity_name = :entity::text)
  ORDER BY visited_at DESC LIMIT 20
) v
