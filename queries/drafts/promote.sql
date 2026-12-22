UPDATE issues i SET is_draft = FALSE, updated_at = NOW()
WHERE i.id::text = lower(:draft) AND i.workspace_id = :workspace::uuid AND i.is_draft
RETURNING issue_row(i) AS issue
