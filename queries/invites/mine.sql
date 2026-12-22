-- Invites sent to the caller's email that they have not accepted yet.
SELECT i.id, i.email, i.role, i.accepted, plane_time(i.created_at) AS created_at,
  jsonb_build_object('id', w.id, 'name', w.name, 'slug', w.slug, 'logo_url', w.logo_url) AS workspace
FROM users u JOIN workspace_invites i ON lower(i.email) = lower(u.email) JOIN workspaces w ON w.id = i.workspace_id
WHERE u.id = :user::uuid AND NOT i.accepted
ORDER BY i.created_at DESC
