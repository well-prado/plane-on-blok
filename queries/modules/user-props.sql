SELECT list_view_props(u.props) || jsonb_build_object('id', u.id, 'module', m.id, 'project', m.project_id, 'workspace', m.workspace_id, 'user', :user::text) AS props
FROM modules m LEFT JOIN module_user_properties u ON u.module_id = m.id AND u.user_id = :user::uuid
WHERE m.id::text = lower(:module) AND m.project_id = :project::uuid
