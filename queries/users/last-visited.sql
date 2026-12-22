-- Always one row: the workspace the caller last opened, else their first; null when they are in none.
SELECT (
  SELECT jsonb_build_object('id', w.id, 'slug', w.slug, 'name', w.name)
  FROM workspace_members m JOIN workspaces w ON w.id = m.workspace_id LEFT JOIN user_profiles p ON p.user_id = m.user_id
  WHERE m.user_id = :user::uuid ORDER BY w.id = p.last_workspace_id DESC NULLS LAST, w.created_at LIMIT 1
) AS workspace
