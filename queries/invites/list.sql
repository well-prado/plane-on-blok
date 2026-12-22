SELECT COALESCE(jsonb_agg(invite_answer(i) ORDER BY i.created_at DESC), '[]') AS invites
FROM workspace_invites i WHERE i.workspace_id = :workspace::uuid AND NOT i.accepted
