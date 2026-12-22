SELECT i.id AS issue_id,
  (SELECT COALESCE(jsonb_agg(a.user_id), '[]') FROM issue_assignees a WHERE a.issue_id = i.id) AS assignees,
  (SELECT COALESCE(jsonb_agg(l.label_id), '[]') FROM issue_labels l WHERE l.issue_id = i.id) AS labels,
  (SELECT COALESCE(jsonb_agg(f.user_id), '[]') FROM issue_subscribers f WHERE f.issue_id = i.id) AS subscribers
FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
