-- An accepted item's work item leaves Triage for the state new ones start in; no row for any other answer.
UPDATE issues i SET updated_at = NOW(), updated_by = :user::uuid,
  state_id = (SELECT s.id FROM states s WHERE s.project_id = i.project_id AND s.state_group <> 'triage' ORDER BY s.is_default DESC, s.sequence LIMIT 1)
FROM intake_issues n, states now
WHERE n.id = :item::uuid AND i.id = n.issue_id AND n.status = 1 AND now.id = i.state_id AND now.state_group = 'triage'
  AND EXISTS (SELECT 1 FROM states s WHERE s.project_id = i.project_id AND s.state_group <> 'triage')
