-- Always one row: `state` is null in a project without a triage state.
SELECT (
  SELECT state_answer(s) FROM states s WHERE s.project_id = :project::uuid AND s.state_group = 'triage' ORDER BY s.sequence LIMIT 1
) AS state
