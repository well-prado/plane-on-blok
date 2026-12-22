-- A member's profile page: who they are, and their part in each project the caller is in. A guest gets neither
-- another person's email nor the projects.
SELECT jsonb_build_object(
  'user_data', jsonb_build_object('first_name', u.first_name, 'last_name', u.last_name, 'avatar_url', NULLIF(u.avatar, ''), 'cover_image_url', u.cover_image,
    'date_joined', plane_time(u.date_joined), 'user_timezone', u.user_timezone, 'display_name', user_answer(u) -> 'display_name')
    || CASE WHEN me.role >= 15 OR u.id = me.user_id THEN jsonb_build_object('email', u.email) ELSE '{}' END,
  'project_data', (
    SELECT COALESCE(jsonb_agg(jsonb_build_object('id', p.id, 'logo_props', p.logo_props, 'created_issues', n.created, 'assigned_issues', n.assigned,
      'completed_issues', n.completed, 'pending_issues', n.pending) ORDER BY p.name), '[]')
    FROM projects p JOIN project_members m ON m.project_id = p.id AND m.user_id = me.user_id, LATERAL (
      SELECT COUNT(*) FILTER (WHERE i.created_by = u.id) AS created, COUNT(a.user_id) AS assigned,
        COUNT(a.user_id) FILTER (WHERE s.state_group = 'completed') AS completed,
        COUNT(a.user_id) FILTER (WHERE s.state_group IN ('backlog', 'unstarted', 'started')) AS pending
      FROM issues i JOIN states s ON s.id = i.state_id LEFT JOIN issue_assignees a ON a.issue_id = i.id AND a.user_id = u.id
      WHERE i.project_id = p.id AND i.archived_at IS NULL AND NOT i.is_draft
    ) n
    WHERE p.workspace_id = me.workspace_id AND p.archived_at IS NULL AND me.role >= 15
  )
) AS profile
FROM users u JOIN workspace_members t ON t.user_id = u.id AND t.workspace_id = :workspace::uuid
JOIN workspace_members me ON me.workspace_id = t.workspace_id AND me.user_id = :user::uuid
WHERE u.id::text = lower(:person)
