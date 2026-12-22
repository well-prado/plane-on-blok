-- The members and who left, whose names stay beside what they wrote. A guest gets nobody's email.
SELECT COALESCE(jsonb_agg(jsonb_build_object('id', m.id, 'role', m.role, 'is_active', m.is_active, 'created_at', plane_time(m.created_at),
  'member', user_answer(u) - CASE WHEN :role::int < 15 AND u.id <> :user::uuid THEN 'email' ELSE '' END
) ORDER BY m.is_active DESC, m.role DESC, u.email), '[]') AS members
FROM (
  SELECT id, user_id, role, created_at, TRUE AS is_active FROM workspace_members WHERE workspace_id = :workspace::uuid
  UNION ALL SELECT id, user_id, role, created_at, FALSE FROM former_members WHERE workspace_id = :workspace::uuid
) m JOIN users u ON u.id = m.user_id
