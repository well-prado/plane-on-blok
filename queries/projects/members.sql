SELECT COALESCE(jsonb_agg(project_member_answer(m) ORDER BY m.role DESC, m.created_at), '[]') AS members
FROM project_members m WHERE m.project_id = :project::uuid
