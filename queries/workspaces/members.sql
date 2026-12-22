SELECT COALESCE(jsonb_agg(jsonb_build_object(
  'id', u.id, 'member', user_answer(u), 'role', m.role, 'is_active', m.is_active, 'created_at', plane_time(m.created_at)
) ORDER BY m.role DESC, u.email), '[]') AS members
FROM workspace_members m JOIN users u ON u.id = m.user_id
WHERE m.workspace_id = :workspace::uuid
