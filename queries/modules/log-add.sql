-- The history of the work items about to enter modules; run it before modules/issues-add.
INSERT INTO issue_activities (id, issue_id, project_id, workspace_id, actor_id, verb, field, new_value, new_identifier, comment)
SELECT gen_random_uuid(), i.id, i.project_id, i.workspace_id, :user::uuid, 'created', 'modules', m.name, m.id, 'added module ' || m.name
FROM modules m JOIN issues i ON i.project_id = m.project_id
WHERE m.project_id = :project::uuid AND :modules::jsonb ? m.id::text AND :issues::jsonb ? i.id::text
  AND NOT EXISTS (SELECT 1 FROM module_issues x WHERE x.module_id = m.id AND x.issue_id = i.id)
