-- Adds whoever has this email, or changes their role; no row when nobody has it.
INSERT INTO workspace_members AS m (id, workspace_id, user_id, role, view_props, default_props, issue_props)
SELECT gen_random_uuid(), :workspace::uuid, u.id, COALESCE((:body::jsonb ->> 'role')::int, 15),
  default_view_props(), default_view_props(), default_view_props()
FROM users u WHERE u.email = lower(btrim(:body::jsonb ->> 'email'))
ON CONFLICT (workspace_id, user_id) DO UPDATE SET role = EXCLUDED.role, updated_at = NOW()
RETURNING m.id, m.role, TRUE AS is_active, plane_time(m.created_at) AS created_at,
  (SELECT user_answer(u) FROM users u WHERE u.id = m.user_id) AS member
