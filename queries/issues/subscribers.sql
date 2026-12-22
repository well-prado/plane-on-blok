-- Who could follow it: the project's members, as the web app lists them.
SELECT (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', m.id, 'member', user_answer(u), 'is_subscribed', EXISTS (SELECT 1 FROM issue_subscribers f WHERE f.issue_id = i.id AND f.user_id = u.id)) ORDER BY m.created_at), '[]')
  FROM project_members m JOIN users u ON u.id = m.user_id WHERE m.project_id = i.project_id) AS subscribers
FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
