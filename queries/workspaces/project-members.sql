SELECT m.id, m.workspace_id, m.project_id, m.user_id, m.role, m.sort_order, m.view_props, m.default_props,
  plane_time(m.created_at) AS created_at, plane_time(m.updated_at) AS updated_at
FROM project_members m WHERE m.workspace_id = :workspace::uuid
ORDER BY m.created_at
