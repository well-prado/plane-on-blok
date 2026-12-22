INSERT INTO stickies AS s (id, workspace_id, owner_id, name, description_html, color)
SELECT gen_random_uuid(), :workspace::uuid, :user::uuid, COALESCE(body ->> 'name', ''),
  COALESCE(NULLIF(body ->> 'description_html', ''), '<p></p>'), COALESCE(NULLIF(body ->> 'color', ''), 'gray')
FROM (SELECT :body::jsonb AS body) new
RETURNING s.id, s.workspace_id, s.owner_id, s.name, s.description_html, s.color, s.sort_order,
  plane_time(s.created_at) AS created_at, plane_time(s.updated_at) AS updated_at
