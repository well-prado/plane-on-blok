SELECT CASE
  WHEN u.is_instance_admin THEN 'You are an admin of this Plane instance, so your account cannot be deactivated.'
  WHEN EXISTS (SELECT 1 FROM workspace_members m WHERE m.user_id = u.id AND only_project_admin(m.workspace_id, u.id))
    THEN 'You are the only admin of some projects: make someone else an admin there first.'
  WHEN EXISTS (SELECT 1 FROM workspace_members m WHERE m.user_id = u.id AND m.role >= 20
    AND EXISTS (SELECT 1 FROM workspace_members o WHERE o.workspace_id = m.workspace_id AND o.user_id <> u.id)
    AND NOT EXISTS (SELECT 1 FROM workspace_members o WHERE o.workspace_id = m.workspace_id AND o.user_id <> u.id AND o.role >= 20))
    THEN 'You are the only admin of some workspaces: make someone else an admin there first.' END AS refused
FROM users u WHERE u.id = :user::uuid
