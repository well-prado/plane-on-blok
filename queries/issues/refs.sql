-- The state and the parent a new or edited work item names, each only when it is one it may have: the
-- state one of its project, the parent another work item of the workspace. A new one (`pick_state`)
-- that names no state gets the project's default.
SELECT asked.state IS NOT NULL AND state.id IS NULL AS wrong_state, asked.parent IS NOT NULL AND parent.id IS NULL AS wrong_parent, parent.id AS parent,
  COALESCE(state.id, CASE WHEN :pick_state::boolean THEN (
    SELECT s.id FROM states s JOIN projects p ON p.id = s.project_id
    WHERE s.project_id = :project::uuid AND s.state_group <> 'triage'
    ORDER BY s.id = p.default_state DESC NULLS LAST, s.is_default DESC, s.sequence LIMIT 1) END) AS state
FROM (
  SELECT lower(COALESCE(NULLIF(body ->> 'state_id', ''), NULLIF(body ->> 'state', ''))) AS state,
    lower(COALESCE(NULLIF(body ->> 'parent_id', ''), NULLIF(body ->> 'parent', ''))) AS parent
  FROM (SELECT :body::jsonb AS body) new
) asked
LEFT JOIN states state ON state.id::text = asked.state AND state.project_id = :project::uuid
LEFT JOIN issues parent ON parent.id::text = asked.parent AND parent.workspace_id = :workspace::uuid AND parent.id::text IS DISTINCT FROM lower(:issue::text)
