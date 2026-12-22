-- Files sent before their project was known (the cover of one being created) join it: only the sender's
-- own, and none that another project holds.
UPDATE file_assets a SET project_id = :project::uuid
WHERE :assets::jsonb ? a.id::text AND a.workspace_id = :workspace::uuid AND a.user_id = :user::uuid AND NOT a.is_deleted
  AND (a.project_id IS NULL OR a.project_id = :project::uuid)
