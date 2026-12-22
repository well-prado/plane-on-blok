INSERT INTO user_favorites (id, workspace_id, user_id, entity_type, entity_identifier, name)
SELECT gen_random_uuid(), p.workspace_id, :user::uuid, 'page', p.id, p.name
FROM pages p
WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid AND NOT EXISTS (
  SELECT 1 FROM user_favorites f WHERE f.user_id = :user::uuid AND f.entity_type = 'page' AND f.entity_identifier = p.id)
