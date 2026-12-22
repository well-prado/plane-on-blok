SELECT project_answer(p, :role::int) || jsonb_build_object('members', (
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', m.id, 'member_id', m.user_id, 'role', m.role, 'member__display_name', u.display_name, 'member__avatar', u.avatar
  ) ORDER BY m.created_at), '[]')
  FROM project_members m JOIN users u ON u.id = m.user_id WHERE m.project_id = p.id
)) AS project
FROM projects p WHERE p.id = :project::uuid
