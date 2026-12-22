-- The state is the asked one when the project has it, else the project's default.
INSERT INTO issues AS i (id, project_id, workspace_id, sequence_id, name, description_html, priority, state_id, is_draft, created_by)
SELECT gen_random_uuid(), :project::uuid, :workspace::uuid, :number::int, COALESCE(NULLIF(body ->> 'name', ''), 'Draft'),
  COALESCE(NULLIF(body ->> 'description_html', ''), '<p></p>'), COALESCE(NULLIF(body ->> 'priority', ''), 'none'),
  (SELECT s.id FROM states s WHERE s.project_id = :project::uuid
   ORDER BY s.id::text = body ->> 'state_id' DESC NULLS LAST, s.is_default DESC, s.sequence LIMIT 1),
  TRUE, :user::uuid
FROM (SELECT :body::jsonb AS body) new
RETURNING issue_row(i) AS issue
