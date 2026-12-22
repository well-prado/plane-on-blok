SELECT list_view_props(u.props) || jsonb_build_object('id', u.id, 'cycle', c.id, 'project', c.project_id, 'workspace', c.workspace_id, 'user', :user::text) AS props
FROM cycles c LEFT JOIN cycle_user_properties u ON u.cycle_id = c.id AND u.user_id = :user::uuid
WHERE c.id::text = lower(:cycle) AND c.project_id = :project::uuid
