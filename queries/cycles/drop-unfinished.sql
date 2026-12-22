DELETE FROM cycle_issues x USING issues i, states s
WHERE i.id = x.issue_id AND s.id = i.state_id
  AND x.cycle_id::text = lower(:cycle) AND i.project_id = :project::uuid AND s.state_group NOT IN ('completed', 'cancelled')
