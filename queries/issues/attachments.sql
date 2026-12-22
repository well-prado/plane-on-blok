-- `attributes`, `asset_url`, `created_by` and `updated_*` are what Plane's web app reads.
SELECT a.id, a.issue_id, a.project_id, a.workspace_id, a.filename, a.content_type, a.size_bytes, a.storage_key, a.uploaded_by,
  jsonb_build_object('name', a.filename, 'type', a.content_type, 'size', a.size_bytes) AS attributes, a.storage_key AS asset_url,
  a.uploaded_by AS created_by, a.uploaded_by AS updated_by, plane_time(a.created_at) AS created_at, plane_time(a.created_at) AS updated_at
FROM issue_attachments a WHERE a.issue_id::text = lower(:issue) AND a.project_id = :project::uuid
ORDER BY a.created_at DESC
