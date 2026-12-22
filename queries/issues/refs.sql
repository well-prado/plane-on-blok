-- The state and the parent a new or edited work item names, each only when it is one it may have: the
-- state one of its project, the parent another work item of the workspace. A new one (`pick_state`)
-- that names no state gets the project's default.
SELECT asked.state IS NOT NULL AND state.id IS NULL AS wrong_state, asked.parent IS NOT NULL AND parent.id IS NULL AS wrong_parent, parent.id AS parent,
  COALESCE(CASE WHEN asked.names_start THEN asked.start_date ELSE left(now.start_date, 10) END > CASE WHEN asked.names_target THEN asked.target_date ELSE left(now.target_date, 10) END, FALSE) AS wrong_dates,
  COALESCE(state.id, CASE WHEN :pick_state::boolean THEN (
    SELECT s.id FROM states s
    WHERE s.project_id = :project::uuid AND s.state_group <> 'triage'
    ORDER BY s.is_default DESC, s.sequence LIMIT 1) END) AS state
FROM (
  SELECT lower(COALESCE(NULLIF(body ->> 'state_id', ''), NULLIF(body ->> 'state', ''))) AS state,
    lower(COALESCE(NULLIF(body ->> 'parent_id', ''), NULLIF(body ->> 'parent', ''))) AS parent,
    left(NULLIF(body ->> 'start_date', ''), 10) AS start_date, left(NULLIF(body ->> 'target_date', ''), 10) AS target_date, body ? 'start_date' AS names_start, body ? 'target_date' AS names_target
  FROM (SELECT :body::jsonb AS body) new
) asked
LEFT JOIN states state ON state.id::text = asked.state AND state.project_id = :project::uuid
LEFT JOIN issues parent ON parent.id::text = asked.parent AND parent.workspace_id = :workspace::uuid AND parent.id::text IS DISTINCT FROM lower(:issue::text)
LEFT JOIN issues now ON now.id::text = lower(:issue::text)
