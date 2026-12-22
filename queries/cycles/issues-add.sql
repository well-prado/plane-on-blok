-- Puts the project's work items the body names (`issues`, or one `issue_id`) in a cycle, out of the one they were in.
INSERT INTO cycle_issues (cycle_id, issue_id)
SELECT c.id, i.id
FROM cycles c JOIN issues i ON i.project_id = c.project_id
WHERE c.id::text = lower(:cycle) AND c.project_id = :project::uuid
  AND (:body::jsonb -> 'issues' ? i.id::text OR :body::jsonb ->> 'issue_id' = i.id::text)
ON CONFLICT (issue_id) DO UPDATE SET cycle_id = EXCLUDED.cycle_id WHERE cycle_issues.cycle_id <> EXCLUDED.cycle_id
