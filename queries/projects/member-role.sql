UPDATE project_members m SET role = :role::int, updated_at = NOW()
WHERE m.project_id = :project::uuid AND m.user_id = :person::uuid
RETURNING project_member_answer(m) || jsonb_build_object('updated_at', plane_time(m.updated_at), 'sort_order', m.sort_order, 'is_active', TRUE,
  'member', (SELECT user_answer(u) - 'email' FROM users u WHERE u.id = m.user_id),
  'project', (SELECT project_brief(p) FROM projects p WHERE p.id = m.project_id),
  'workspace', (SELECT workspace_brief(w) FROM workspaces w WHERE w.id = m.workspace_id)) AS member
