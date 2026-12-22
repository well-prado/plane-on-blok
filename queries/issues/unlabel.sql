DELETE FROM issue_labels a USING (SELECT COALESCE(:body::jsonb -> 'label_ids', :body::jsonb -> 'labels') AS ids) asked
WHERE a.issue_id = :issue::uuid AND jsonb_typeof(asked.ids) = 'array' AND NOT asked.ids ? a.label_id::text
