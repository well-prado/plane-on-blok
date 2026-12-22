-- What was done or cancelled and nobody touched for as many months as the project's `archive_in` is archived.
UPDATE issues i SET archived_at = NOW(), updated_by = NULL
FROM projects p
WHERE i.project_id = p.id AND p.archive_in > 0 AND p.archived_at IS NULL AND i.archived_at IS NULL AND NOT i.is_draft
  AND i.updated_at < NOW() - p.archive_in * INTERVAL '30 days'
  AND EXISTS (SELECT 1 FROM states s WHERE s.id = i.state_id AND s.state_group IN ('completed', 'cancelled'))
  AND NOT EXISTS (SELECT 1 FROM cycle_issues x JOIN cycles c ON c.id = x.cycle_id WHERE x.issue_id = i.id AND left(c.end_date, 10) >= CURRENT_DATE::text)
  AND NOT EXISTS (SELECT 1 FROM module_issues x JOIN modules m ON m.id = x.module_id WHERE x.issue_id = i.id AND left(m.target_date, 10) >= CURRENT_DATE::text)
