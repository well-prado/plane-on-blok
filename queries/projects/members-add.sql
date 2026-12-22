INSERT INTO project_members AS m (id, workspace_id, project_id, user_id, role, view_props, default_props)
SELECT DISTINCT ON (w.user_id) gen_random_uuid(), w.workspace_id, :project::uuid, w.user_id, COALESCE((a.item ->> 'role')::int, 5), default_view_props(), default_view_props()
FROM jsonb_array_elements(:members::jsonb) a (item)
JOIN workspace_members w ON w.workspace_id = :workspace::uuid AND w.user_id::text = lower(a.item ->> 'member_id')
ON CONFLICT (project_id, user_id) DO UPDATE SET role = EXCLUDED.role, updated_at = NOW()
RETURNING project_member_answer(m) || jsonb_build_object('project', m.project_id) AS member
