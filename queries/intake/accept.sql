-- An accepted item's work item leaves Triage for the project's default state; no row for any other answer.
UPDATE issues i SET updated_at = NOW(),
  state_id = (SELECT s.id FROM states s WHERE s.project_id = i.project_id AND s.state_group <> 'triage' ORDER BY s.is_default DESC, s.sequence LIMIT 1)
FROM intake_issues n
WHERE n.id = :item::uuid AND i.id = n.issue_id AND n.status = 1
  AND EXISTS (SELECT 1 FROM states s WHERE s.project_id = i.project_id AND s.state_group <> 'triage')
