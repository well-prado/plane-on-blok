UPDATE workspace_members m SET role = :role::int, updated_at = NOW()
WHERE m.workspace_id = :workspace::uuid AND m.user_id = :person::uuid
RETURNING jsonb_build_object('id', m.id, 'member', (SELECT user_answer(u) FROM users u WHERE u.id = m.user_id), 'role', m.role, 'is_active', TRUE,
  'created_at', plane_time(m.created_at), 'updated_at', plane_time(m.updated_at)) AS member
