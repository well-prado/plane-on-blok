-- A new sticky goes to the top: the list is by sort_order, highest first.
INSERT INTO stickies AS s (id, workspace_id, owner_id, name, description_html, description, color, background_color, logo_props, sort_order)
SELECT gen_random_uuid(), :workspace::uuid, :user::uuid, COALESCE(body ->> 'name', ''), COALESCE(NULLIF(body ->> 'description_html', ''), '<p></p>'),
  COALESCE(NULLIF(body -> 'description', 'null'), '{}'), body ->> 'color', body ->> 'background_color', COALESCE(NULLIF(body -> 'logo_props', 'null'), '{}'),
  COALESCE((body ->> 'sort_order')::float8, (SELECT MAX(o.sort_order) + 10000 FROM stickies o WHERE o.workspace_id = :workspace::uuid AND o.owner_id = :user::uuid), 65535)
FROM (SELECT :body::jsonb AS body) new
RETURNING sticky_answer(s) AS sticky
