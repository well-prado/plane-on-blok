-- One line of a work item's history that its own tables can't write: they no longer have what left, nor who took it.
INSERT INTO issue_activities (id, issue_id, project_id, workspace_id, actor_id, verb, field, old_value, new_value, old_identifier, new_identifier, comment, created_at)
SELECT gen_random_uuid(), i.id, i.project_id, i.workspace_id, :user::uuid, :verb, :field, :was::text, :becomes::text, :old_id::uuid, :new_id::uuid, :comment, clock_timestamp()
FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
