SELECT jsonb_build_object('id', v.id, 'workspace', v.workspace_id, 'project', v.project_id, 'issue', v.issue_id, 'last_saved_at', plane_time(v.last_saved_at), 'owned_by', v.owned_by,
  'description_html', v.description_html, 'description_stripped', strip_tags(v.description_html), 'description_binary', NULL, 'description_json', '{}'::jsonb,
  'created_at', plane_time(v.created_at), 'updated_at', plane_time(v.last_saved_at), 'created_by', v.owned_by, 'updated_by', v.owned_by) AS version
FROM issue_description_versions v WHERE v.id::text = lower(:version) AND v.issue_id::text = lower(:issue) AND v.project_id = :project::uuid
