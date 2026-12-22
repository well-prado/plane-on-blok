SELECT to_jsonb(v) || jsonb_build_object('created_at', plane_time(v.created_at), 'updated_at', plane_time(v.updated_at)) AS view
FROM issue_views v WHERE v.id::text = lower(:view) AND v.workspace_id = :workspace::uuid
