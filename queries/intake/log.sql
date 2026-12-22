-- The line for an answer to an intake item, written before it.
INSERT INTO issue_activities (id, issue_id, project_id, workspace_id, actor_id, verb, field, old_value, new_value, comment, created_at)
SELECT gen_random_uuid(), n.issue_id, n.project_id, n.workspace_id, :user::uuid, now.status::text, 'intake', intake_status(n.status), intake_status(now.status), 'updated the intake status', clock_timestamp()
FROM intake_issues n, (SELECT (:body::jsonb ->> 'status')::int AS status) now WHERE n.id = :item::uuid AND now.status IS NOT NULL AND :role::int > 15
