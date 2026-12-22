INSERT INTO user_favorites AS f (id, workspace_id, user_id, entity_type, entity_identifier, name, is_folder, parent_id)
SELECT gen_random_uuid(), :workspace::uuid, :user::uuid, COALESCE(NULLIF(body ->> 'entity_type', ''), 'project'),
  (body ->> 'entity_identifier')::uuid, COALESCE(body ->> 'name', ''), COALESCE((body ->> 'is_folder')::boolean, FALSE), (body ->> 'parent')::uuid
FROM (SELECT :body::jsonb AS body) new
RETURNING f.id, f.workspace_id, f.user_id, f.entity_type, f.entity_identifier, f.name, f.is_folder, f.parent_id, f.sequence,
  plane_time(f.created_at) AS created_at, plane_time(f.updated_at) AS updated_at
