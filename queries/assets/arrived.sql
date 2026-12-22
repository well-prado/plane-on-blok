-- A file whose bytes have arrived, for who may put it to use.
SELECT a.id, a.entity_type FROM file_assets a
WHERE a.id::text = lower(:asset) AND a.is_uploaded AND NOT a.is_deleted
  AND a.workspace_id IS NOT DISTINCT FROM :workspace::uuid AND (:project::text IS NULL OR a.project_id::text = lower(:project))
  AND may_change_asset(a, :user::uuid, :role::int)
