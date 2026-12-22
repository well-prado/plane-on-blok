-- Adds the project's work items the body names (`issues`, or one `issue_id`) to one of its modules.
INSERT INTO module_issues (module_id, issue_id)
SELECT x.id, i.id
FROM modules x JOIN issues i ON i.project_id = x.project_id
WHERE x.id::text = lower(:module) AND x.project_id = :project::uuid
  AND (:body::jsonb -> 'issues' ? i.id::text OR :body::jsonb ->> 'issue_id' = i.id::text)
ON CONFLICT DO NOTHING
