-- Puts work items of the project in modules of the project; both are JSON lists of ids.
INSERT INTO module_issues (module_id, issue_id)
SELECT m.id, i.id
FROM modules m JOIN issues i ON i.project_id = m.project_id
WHERE m.project_id = :project::uuid AND :modules::jsonb ? m.id::text AND :issues::jsonb ? i.id::text
ON CONFLICT DO NOTHING
