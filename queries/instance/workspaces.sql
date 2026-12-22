SELECT COUNT(*) AS total, COALESCE(jsonb_agg(workspace_answer(w, 20) || jsonb_build_object(
  'total_projects', (SELECT COUNT(*) FROM projects p WHERE p.workspace_id = w.id),
  'total_issues', (SELECT COUNT(*) FROM issues i WHERE i.workspace_id = w.id)) ORDER BY w.created_at DESC), '[]') AS workspaces
FROM workspaces w
