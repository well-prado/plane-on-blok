-- The history of the work items about to enter a cycle; run it before cycles/issues-add, while the old cycle is there.
INSERT INTO issue_activities (id, issue_id, project_id, workspace_id, actor_id, verb, field, old_value, new_value, old_identifier, new_identifier, comment)
SELECT gen_random_uuid(), i.id, i.project_id, i.workspace_id, :user::uuid, CASE WHEN was.id IS NULL THEN 'created' ELSE 'updated' END, 'cycles',
  was.name, c.name, was.id, c.id, CASE WHEN was.id IS NULL THEN 'added cycle ' || c.name ELSE 'updated cycle from ' || was.name || ' to ' || c.name END
FROM cycles c JOIN issues i ON i.project_id = c.project_id
LEFT JOIN cycle_issues x ON x.issue_id = i.id LEFT JOIN cycles was ON was.id = x.cycle_id
WHERE c.id::text = lower(:cycle) AND c.project_id = :project::uuid AND was.id IS DISTINCT FROM c.id
  AND (:body::jsonb -> 'issues' ? i.id::text OR :body::jsonb ->> 'issue_id' = i.id::text)
