-- The history of a work item about to leave a cycle, or of all of them when no `issue` is named; run it before the delete.
INSERT INTO issue_activities (id, issue_id, project_id, workspace_id, actor_id, verb, field, old_value, old_identifier, comment)
SELECT gen_random_uuid(), i.id, i.project_id, i.workspace_id, :user::uuid, 'deleted', 'cycles', c.name, c.id, 'removed this issue from ' || c.name
FROM cycles c JOIN cycle_issues x ON x.cycle_id = c.id JOIN issues i ON i.id = x.issue_id
WHERE c.id::text = lower(:cycle) AND c.project_id = :project::uuid AND (:issue::text IS NULL OR i.id::text = lower(:issue))
