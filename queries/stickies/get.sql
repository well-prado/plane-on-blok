SELECT to_jsonb(s) || jsonb_build_object('created_at', plane_time(s.created_at), 'updated_at', plane_time(s.updated_at)) AS sticky
FROM stickies s WHERE s.id::text = lower(:sticky) AND s.workspace_id = :workspace::uuid AND s.owner_id = :user::uuid
