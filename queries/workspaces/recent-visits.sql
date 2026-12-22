SELECT v.id, v.workspace_id, v.user_id, v.entity_name, v.entity_identifier, plane_time(v.visited_at) AS visited_at
FROM recent_visits v WHERE v.workspace_id = :workspace::uuid AND v.user_id = :user::uuid
ORDER BY v.visited_at DESC LIMIT 20
