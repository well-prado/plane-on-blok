UPDATE file_assets a SET is_deleted = TRUE
WHERE a.id::text = lower(:asset) AND a.workspace_id = :workspace::uuid AND NOT a.is_deleted
  AND (:project::text IS NULL OR a.project_id::text = lower(:project))
  AND may_change_asset(a, :user::uuid, :role::int)
