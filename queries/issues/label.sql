-- Only labels of the project.
INSERT INTO issue_labels (issue_id, label_id)
SELECT :issue::uuid, l.id FROM labels l, (SELECT COALESCE(:body::jsonb -> 'label_ids', :body::jsonb -> 'labels') AS ids) asked
WHERE l.project_id = :project::uuid AND jsonb_typeof(asked.ids) = 'array' AND asked.ids ? l.id::text
ON CONFLICT DO NOTHING
