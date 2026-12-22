-- The changes of a work item, or its comments (`type` issue-comment). The web app asks again for the
-- ones after the last it has (`since`), whose time it got in milliseconds.
SELECT CASE WHEN :type::text = 'issue-comment' THEN (
    SELECT COALESCE(jsonb_agg(comment_answer(c) ORDER BY c.created_at), '[]') FROM issue_comments c
    WHERE c.issue_id = i.id AND (:since::text IS NULL OR date_trunc('milliseconds', c.created_at) > :since::timestamptz)
  ) ELSE (
    SELECT COALESCE(jsonb_agg(activity_answer(a) ORDER BY a.created_at), '[]') FROM issue_activities a
    WHERE a.issue_id = i.id AND (:since::text IS NULL OR date_trunc('milliseconds', a.created_at) > :since::timestamptz)
  ) END AS history
FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
