-- A member by the membership's id or the person's; only the id asked for when there is none.
SELECT COALESCE((
  SELECT to_jsonb(m) || jsonb_build_object('created_at', plane_time(m.created_at), 'updated_at', plane_time(m.updated_at))
  FROM workspace_members m WHERE lower(:member) IN (m.id::text, m.user_id::text) AND m.workspace_id = :workspace::uuid
), jsonb_build_object('id', :member::text)) AS member
