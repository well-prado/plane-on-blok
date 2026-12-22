SELECT jsonb_build_object(
  'id', m.id, 'role', m.role, 'sort_order', m.sort_order, 'is_active', TRUE, 'comment', NULL,
  'member', user_answer(u),
  'workspace', jsonb_build_object('id', w.id, 'name', w.name, 'slug', w.slug, 'logo_url', w.logo_url),
  'project', jsonb_build_object('id', p.id, 'identifier', p.identifier, 'name', p.name, 'description', p.description,
                                'logo_props', p.logo_props, 'cover_image', p.cover_image, 'cover_image_url', p.cover_image),
  'view_props', CASE WHEN m.view_props = '{}'::jsonb THEN default_view_props() ELSE m.view_props END,
  'default_props', CASE WHEN m.default_props = '{}'::jsonb THEN default_view_props() ELSE m.default_props END,
  'preferences', project_preferences(m),
  'created_at', plane_time(m.created_at), 'updated_at', plane_time(m.updated_at), 'deleted_at', NULL
) AS member
FROM project_members m
JOIN users u ON u.id = m.user_id
JOIN projects p ON p.id = m.project_id
JOIN workspaces w ON w.id = m.workspace_id
WHERE m.project_id = :project::uuid AND m.user_id = :user::uuid
