-- Whether a workspace holds a file, for a member of it.
SELECT COUNT(*) > 0 AS "exists",
  jsonb_agg(jsonb_build_object('id', a.id, 'is_uploaded', a.is_uploaded, 'size_bytes', a.size_bytes, 'filename', a.filename, 'content_type', a.content_type)) -> 0 AS asset
FROM file_assets a WHERE a.id::text = lower(:asset) AND a.workspace_id = :workspace::uuid AND NOT a.is_deleted
