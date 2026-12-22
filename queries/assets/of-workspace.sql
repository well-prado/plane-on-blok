SELECT a.id, a.workspace_id, a.project_id, a.issue_id, a.user_id, a.entity_type, a.filename, a.content_type, a.size_bytes, a.disk_path,
  a.is_uploaded, a.is_deleted, plane_time(a.created_at) AS created_at
FROM file_assets a WHERE a.workspace_id = :workspace::uuid AND NOT a.is_deleted
ORDER BY a.created_at DESC LIMIT 100
