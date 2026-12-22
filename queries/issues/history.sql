-- The changes of a work item, its comments (`type` issue-comment) or, with no `type`, both by time. The
-- web app asks again for the ones after the last it has (`since`), whose time it got in milliseconds.
SELECT COALESCE((SELECT jsonb_agg(line.answer ORDER BY line.at) FROM (
  SELECT activity_answer(a) AS answer, a.created_at AS at FROM issue_activities a WHERE a.issue_id = i.id AND COALESCE(:type::text, '') <> 'issue-comment'
  UNION ALL SELECT comment_answer(c), c.created_at FROM issue_comments c WHERE c.issue_id = i.id AND COALESCE(:type::text, '') <> 'issue-property'
) line WHERE :since::text IS NULL OR date_trunc('milliseconds', line.at) > :since::timestamptz), '[]') AS history
FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
