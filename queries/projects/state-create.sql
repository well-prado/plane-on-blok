INSERT INTO states AS s (id, project_id, workspace_id, name, color, state_group, description, sequence)
SELECT gen_random_uuid(), :project::uuid, :workspace::uuid, COALESCE(NULLIF(body ->> 'name', ''), 'State'),
  COALESCE(NULLIF(body ->> 'color', ''), '#60646C'), COALESCE(NULLIF(body ->> 'group', ''), 'unstarted'),
  COALESCE(body ->> 'description', ''), COALESCE((body ->> 'sequence')::float8, (SELECT MAX(x.sequence) + 15000 FROM states x WHERE x.project_id = :project::uuid AND x.state_group <> 'triage'), 15000)
FROM (SELECT :body::jsonb AS body) new
RETURNING state_answer(s) AS state
