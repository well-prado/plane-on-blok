-- What nobody touched for as many months as the project's `close_in` is closed, to its closing state
-- or its first cancelled one. A work item of a cycle or module still running stays.
UPDATE issues i SET state_id = target.id, updated_at = NOW(), updated_by = NULL, completed_at = CASE WHEN target.state_group = 'completed' THEN NOW() END
FROM projects p, LATERAL (SELECT s.id, s.state_group FROM states s WHERE s.project_id = p.id AND s.state_group IN ('cancelled', 'completed') ORDER BY s.id = p.default_state DESC NULLS LAST, s.state_group, s.sequence LIMIT 1) target
WHERE i.project_id = p.id AND p.close_in > 0 AND p.archived_at IS NULL AND i.archived_at IS NULL AND NOT i.is_draft
  AND i.updated_at < NOW() - p.close_in * INTERVAL '30 days'
  AND EXISTS (SELECT 1 FROM states s WHERE s.id = i.state_id AND s.state_group IN ('backlog', 'unstarted', 'started'))
  AND NOT EXISTS (SELECT 1 FROM cycle_issues x JOIN cycles c ON c.id = x.cycle_id WHERE x.issue_id = i.id AND left(c.end_date, 10) >= CURRENT_DATE::text)
  AND NOT EXISTS (SELECT 1 FROM module_issues x JOIN modules m ON m.id = x.module_id WHERE x.issue_id = i.id AND left(m.target_date, 10) >= CURRENT_DATE::text)
