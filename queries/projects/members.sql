SELECT COALESCE(jsonb_agg(jsonb_build_object(
  'id', u.id, 'role', m.role, 'original_role', m.role, 'member', user_answer(u), 'created_at', plane_time(m.created_at)
) ORDER BY m.role DESC, m.created_at), '[]') AS members
FROM project_members m JOIN users u ON u.id = m.user_id
WHERE m.project_id = :project::uuid
