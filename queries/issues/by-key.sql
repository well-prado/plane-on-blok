SELECT issue_detail(i, :user::uuid, COALESCE(:expand::text, '')) AS issue
FROM issues i JOIN projects p ON p.id = i.project_id LEFT JOIN project_members m ON m.project_id = p.id AND m.user_id = :user::uuid
WHERE i.workspace_id = :workspace::uuid AND upper(p.identifier) || '-' || i.sequence_id = upper(:key) AND NOT i.is_draft
  AND (m.id IS NOT NULL OR p.network = 2 OR :role::int = 20) AND may_see_issue(i, :user::uuid)
