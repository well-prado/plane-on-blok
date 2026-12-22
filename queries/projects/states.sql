SELECT COALESCE(jsonb_agg(state_answer(s) ORDER BY s.sequence), '[]') AS states
FROM states s WHERE s.project_id = :project::uuid AND s.state_group <> 'triage'
