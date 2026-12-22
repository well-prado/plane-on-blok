-- Where a person lands after signing in: the workspace they last opened, if still in it, else their first.
WITH mine AS (
  SELECT w.id, w.slug, w.id = p.last_workspace_id AS last, w.created_at
  FROM workspace_members m JOIN workspaces w ON w.id = m.workspace_id LEFT JOIN user_profiles p ON p.user_id = m.user_id
  WHERE m.user_id = :user::uuid
)
SELECT u.id, u.email, jsonb_build_object(
  'last_workspace_id', last.id, 'last_workspace_slug', last.slug, 'fallback_workspace_id', first.id, 'fallback_workspace_slug', first.slug,
  'invites', (SELECT COUNT(*) FROM workspace_invites i WHERE lower(i.email) = lower(u.email) AND NOT i.accepted)
) AS workspace
FROM users u
LEFT JOIN LATERAL (SELECT id, slug FROM mine ORDER BY created_at LIMIT 1) first ON TRUE
LEFT JOIN LATERAL (SELECT id, slug FROM mine ORDER BY last DESC NULLS LAST, created_at LIMIT 1) last ON TRUE
WHERE u.id = :user::uuid
