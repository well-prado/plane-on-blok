-- Whether one of the picked projects of the workspace is secret: only an admin of the workspace joins one by themself.
SELECT EXISTS (SELECT 1 FROM projects p WHERE p.workspace_id = :workspace::uuid AND p.network = 0 AND :projects::jsonb ? p.id::text) AS secret,
  (SELECT m.role FROM workspace_members m WHERE m.workspace_id = :workspace::uuid AND m.user_id = :user::uuid) AS role
