-- A folder, or a thing of the workspace the caller can see; one that is a favorite already is answered as it is.
INSERT INTO user_favorites AS f (id, workspace_id, user_id, entity_type, entity_identifier, project_id, name, is_folder, parent_id, sequence)
SELECT gen_random_uuid(), :workspace::uuid, :user::uuid, new.kind, t.id, t.project_id, COALESCE(NULLIF(new.body ->> 'name', ''), t.name, ''), new.kind = 'folder', p.id,
  COALESCE((SELECT MAX(x.sequence) + 10000 FROM user_favorites x WHERE x.workspace_id = :workspace::uuid AND x.user_id = :user::uuid), 65535)
FROM (SELECT :body::jsonb AS body, COALESCE(NULLIF(:body::jsonb ->> 'entity_type', ''), 'project') AS kind) new
LEFT JOIN favorite_target(new.kind, new.body ->> 'entity_identifier', :user::uuid) t ON t.workspace_id = :workspace::uuid
LEFT JOIN user_favorites p ON p.id::text = lower(new.body ->> 'parent') AND p.is_folder AND p.user_id = :user::uuid
WHERE new.kind = 'folder' OR t.id IS NOT NULL
ON CONFLICT (user_id, entity_type, entity_identifier) WHERE entity_identifier IS NOT NULL DO UPDATE SET updated_at = f.updated_at
RETURNING favorite_answer(f) AS favorite
