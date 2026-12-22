-- What the description was, the last one first.
SELECT COALESCE(jsonb_agg(jsonb_build_object('id', v.id, 'workspace', v.workspace_id, 'project', v.project_id, 'issue', v.issue_id, 'last_saved_at', plane_time(v.last_saved_at), 'owned_by', v.owned_by,
  'created_at', plane_time(v.created_at), 'updated_at', plane_time(v.last_saved_at), 'created_by', v.owned_by, 'updated_by', v.owned_by) ORDER BY v.created_at DESC), '[]') AS versions, COUNT(*) AS total
FROM issue_description_versions v WHERE v.issue_id::text = lower(:issue) AND v.project_id = :project::uuid
