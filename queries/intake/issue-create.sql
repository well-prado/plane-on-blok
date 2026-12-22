-- The work item an intake brings, waiting in Triage until someone accepts it.
INSERT INTO issues (id, project_id, workspace_id, sequence_id, name, description_html, priority, state_id, created_by)
SELECT gen_random_uuid(), :project::uuid, :workspace::uuid, :number::int, COALESCE(NULLIF(issue ->> 'name', ''), 'Intake item'),
  COALESCE(NULLIF(issue ->> 'description_html', ''), '<p></p>'), COALESCE(NULLIF(issue ->> 'priority', ''), 'none'),
  (SELECT s.id FROM states s WHERE s.project_id = :project::uuid ORDER BY s.state_group <> 'triage', s.sequence LIMIT 1), :user::uuid
FROM (SELECT COALESCE(NULLIF(:body::jsonb -> 'issue', 'null'), :body::jsonb) AS issue) new
RETURNING id
