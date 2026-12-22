SELECT jsonb_build_object(
  'id', m.id, 'member', m.user_id, 'workspace', m.workspace_id, 'role', m.role, 'company_role', NULL, 'is_active', TRUE,
  'draft_issue_count', (SELECT COUNT(*) FROM issues i WHERE i.workspace_id = m.workspace_id AND i.created_by = m.user_id AND i.is_draft),
  'view_props', CASE WHEN m.view_props = '{}'::jsonb THEN default_view_props() ELSE m.view_props END,
  'default_props', CASE WHEN m.default_props = '{}'::jsonb THEN default_view_props() ELSE m.default_props END,
  'issue_props', CASE WHEN m.issue_props = '{}'::jsonb THEN default_view_props() ELSE m.issue_props END,
  'created_at', plane_time(m.created_at), 'updated_at', plane_time(m.updated_at), 'deleted_at', NULL
) AS member
FROM workspace_members m WHERE m.workspace_id = :workspace::uuid AND m.user_id = :user::uuid
