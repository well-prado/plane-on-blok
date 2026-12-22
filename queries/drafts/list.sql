SELECT COALESCE(jsonb_agg(issue_row(i) ORDER BY i.updated_at DESC), '[]') AS issues, COUNT(*) AS total
FROM issues i
WHERE i.workspace_id = :workspace::uuid AND i.is_draft AND i.created_by = :user::uuid
