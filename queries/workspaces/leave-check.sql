SELECT m.user_id AS person, CASE
  WHEN m.role >= 20 AND NOT EXISTS (SELECT 1 FROM workspace_members o WHERE o.workspace_id = m.workspace_id AND o.user_id <> m.user_id AND o.role >= 20)
    THEN 'You are the only admin of this workspace: make someone else an admin, or delete the workspace.'
  WHEN only_project_admin(m.workspace_id, m.user_id)
    THEN 'You are the only admin of some projects: make someone else an admin there first.' END AS refused
FROM workspace_members m WHERE m.workspace_id = :workspace::uuid AND m.user_id = :user::uuid
