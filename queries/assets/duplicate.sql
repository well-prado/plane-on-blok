-- A copy in `project`, one of the same workspace, or where the file is when that names none.
INSERT INTO file_assets (id, workspace_id, project_id, issue_id, user_id, entity_type, filename, content_type, size_bytes, disk_path, content)
SELECT new.id, a.workspace_id, COALESCE((SELECT p.id FROM projects p WHERE p.id::text = lower(:project) AND p.workspace_id = a.workspace_id), a.project_id),
  a.issue_id, :user::uuid, a.entity_type, 'copy-' || a.filename, a.content_type, a.size_bytes,
  CASE WHEN a.content IS NULL THEN a.disk_path ELSE 'db:file_assets/' || new.id END, a.content
FROM file_assets a, (SELECT gen_random_uuid() AS id) new
WHERE a.id::text = lower(:asset) AND a.workspace_id = :workspace::uuid AND a.is_uploaded AND NOT a.is_deleted
RETURNING id
