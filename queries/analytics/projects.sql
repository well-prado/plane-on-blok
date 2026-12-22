-- A line for each project the caller may see, or for those of `project_ids`.
SELECT COALESCE(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name, 'identifier', p.identifier,
  'total_issues', (SELECT COUNT(*) FROM issues i JOIN states s ON s.id = i.state_id WHERE i.project_id = p.id AND i.archived_at IS NULL AND NOT i.is_draft AND s.state_group <> 'triage' AND may_see_issue(i, :user::uuid)),
  'completed_issues', (SELECT COUNT(*) FROM issues i JOIN states s ON s.id = i.state_id
    WHERE i.project_id = p.id AND i.archived_at IS NULL AND NOT i.is_draft AND s.state_group IN ('completed', 'cancelled') AND may_see_issue(i, :user::uuid)),
  'total_cycles', (SELECT COUNT(*) FROM cycles c WHERE c.project_id = p.id), 'total_modules', (SELECT COUNT(*) FROM modules m WHERE m.project_id = p.id),
  'total_members', (SELECT COUNT(*) FROM project_members m WHERE m.project_id = p.id)) ORDER BY p.name), '[]') AS projects
FROM projects p
WHERE p.workspace_id = :workspace::uuid AND (COALESCE(:ids::text, '') = '' OR p.id::text = ANY (string_to_array(lower(:ids::text), ',')))
  AND (:role::int = 20 OR (p.network = 2 AND :role::int > 5) OR EXISTS (SELECT 1 FROM project_members m WHERE m.project_id = p.id AND m.user_id = :user::uuid))
