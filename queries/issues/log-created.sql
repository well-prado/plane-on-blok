INSERT INTO issue_activities (id, issue_id, project_id, workspace_id, actor_id, verb, field, new_value, comment)
SELECT gen_random_uuid(), i.id, i.project_id, i.workspace_id, :user::uuid, 'created', 'issue', i.name, 'created the issue' FROM issues i WHERE i.id = :issue::uuid
