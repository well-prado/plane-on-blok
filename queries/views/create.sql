INSERT INTO issue_views AS v (id, project_id, workspace_id, name, description, filters, rich_filters, display_filters, display_properties, logo_props, access, owned_by, created_by, updated_by)
SELECT gen_random_uuid(), :project::uuid, :workspace::uuid, COALESCE(NULLIF(body ->> 'name', ''), 'View'), COALESCE(body ->> 'description', ''),
  edited_object(body, 'filters', '{}'), edited_object(body, 'rich_filters', '{}'), edited_object(body, 'display_filters', '{}'),
  edited_object(body, 'display_properties', '{}'), edited_object(body, 'logo_props', '{}'), COALESCE((body ->> 'access')::int, 1), :user::uuid, :user::uuid, :user::uuid
FROM (SELECT :body::jsonb AS body) new
RETURNING view_answer(v, :user::uuid) AS view
