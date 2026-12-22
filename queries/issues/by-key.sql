SELECT issue_row(i) AS issue
FROM issues i JOIN projects p ON p.id = i.project_id
WHERE i.workspace_id = :workspace::uuid AND upper(p.identifier) || '-' || i.sequence_id = upper(:key) AND i.archived_at IS NULL AND NOT i.is_draft
