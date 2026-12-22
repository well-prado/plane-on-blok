-- A file of a work item before its bytes: the row waits for them, out of every list until they come.
INSERT INTO file_assets AS a (id, workspace_id, project_id, issue_id, user_id, entity_type, filename, content_type, size_bytes, disk_path, is_uploaded)
SELECT new.id, i.workspace_id, i.project_id, i.id, :user::uuid, 'ISSUE_ATTACHMENT', regexp_replace(:name, '[/\\[:cntrl:]]', '_', 'g'),
  COALESCE(NULLIF(:type::text, ''), 'application/octet-stream'), COALESCE(:size::int, 0), 'db:file_assets/' || new.id, FALSE
FROM issues i, (SELECT gen_random_uuid() AS id) new
WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
RETURNING a.id, '/api/assets/v2/download/' || a.id || '/' AS asset_url, '/api/assets/v2/upload/' || a.id || '/' AS upload_url,
  jsonb_build_object('id', a.id, 'issue_id', a.issue_id, 'attributes', jsonb_build_object('name', a.filename, 'type', a.content_type, 'size', a.size_bytes),
    'asset_url', '/api/assets/v2/download/' || a.id || '/', 'created_by', a.user_id, 'updated_by', a.user_id,
    'created_at', plane_time(a.created_at), 'updated_at', plane_time(a.created_at)) AS attachment
