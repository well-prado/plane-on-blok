INSERT INTO pages AS p (id, project_id, workspace_id, name, description_html, color, access, parent_id, logo_props, view_props, owned_by, created_by, updated_by)
SELECT gen_random_uuid(), :project::uuid, :workspace::uuid, COALESCE(body ->> 'name', 'Untitled'),
  COALESCE(NULLIF(body ->> 'description_html', ''), '<p></p>'), COALESCE(body ->> 'color', ''), COALESCE((body ->> 'access')::int, 0),
  (SELECT x.id FROM pages x WHERE x.id::text = lower(body ->> 'parent') AND x.project_id = :project::uuid),
  edited_object(body, 'logo_props', '{}'), edited_object(body, 'view_props', '{"full_width": false}'), :user::uuid, :user::uuid, :user::uuid
FROM (SELECT :body::jsonb AS body) new
RETURNING p.id
