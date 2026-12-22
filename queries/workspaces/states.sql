SELECT COALESCE(jsonb_agg(state_answer(s) ORDER BY s.sequence, s.created_at), '[]') AS states
FROM states s WHERE s.workspace_id = :workspace::uuid AND s.state_group <> 'triage'
