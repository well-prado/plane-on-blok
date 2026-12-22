SELECT COALESCE(jsonb_agg(to_jsonb(i) || jsonb_build_object('created_at', plane_time(i.created_at)) ORDER BY i.created_at DESC), '[]') AS invites
FROM workspace_invites i WHERE i.workspace_id = :workspace::uuid AND NOT i.accepted
