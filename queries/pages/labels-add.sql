INSERT INTO page_labels (page_id, label_id)
SELECT p.id, l.id FROM pages p JOIN labels l ON l.workspace_id = p.workspace_id AND (l.project_id IS NULL OR l.project_id = p.project_id)
WHERE p.id = :page::uuid AND :body::jsonb -> 'labels' ? l.id::text
ON CONFLICT DO NOTHING
