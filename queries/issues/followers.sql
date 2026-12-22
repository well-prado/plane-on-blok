SELECT EXISTS (SELECT 1 FROM issue_subscribers f WHERE f.issue_id = i.id AND f.user_id::text = lower(:follower)) AS subscribed,
  (SELECT COALESCE(jsonb_agg(to_jsonb(f)), '[]') FROM issue_subscribers f WHERE f.issue_id = i.id) AS subscribers
FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
