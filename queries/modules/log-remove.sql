-- The history of the work items about to leave modules (every one of them when no `issues` are named); run it before the delete.
INSERT INTO issue_activities (id, issue_id, project_id, workspace_id, actor_id, verb, field, old_value, old_identifier, comment)
SELECT gen_random_uuid(), i.id, i.project_id, i.workspace_id, :user::uuid, 'deleted', 'modules', m.name, m.id, 'removed this issue from ' || m.name
FROM modules m JOIN module_issues x ON x.module_id = m.id JOIN issues i ON i.id = x.issue_id
WHERE m.project_id = :project::uuid AND :modules::jsonb ? m.id::text AND (:issues::jsonb IS NULL OR :issues::jsonb ? i.id::text)
