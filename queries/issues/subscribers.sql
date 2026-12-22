SELECT (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', u.id, 'email', u.email, 'display_name', u.display_name)), '[]')
  FROM issue_subscribers f JOIN users u ON u.id = f.user_id WHERE f.issue_id = i.id) AS subscribers
FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
