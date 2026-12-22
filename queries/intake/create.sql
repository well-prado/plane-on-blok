INSERT INTO intake_issues AS n (id, project_id, workspace_id, issue_id, status, source, created_by)
VALUES (gen_random_uuid(), :project::uuid, :workspace::uuid, :issue::uuid, -2, COALESCE(NULLIF(:body::jsonb ->> 'source', ''), 'IN-APP'), :user::uuid)
RETURNING intake_answer(n) AS item
