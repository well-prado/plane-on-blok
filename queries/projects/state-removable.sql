-- The state, and why it can't be deleted, if it can't.
SELECT s.id, state_answer(s) AS state, s.is_default, EXISTS (SELECT 1 FROM issues i WHERE i.state_id = s.id) AS used
FROM states s WHERE s.id::text = lower(:state) AND s.project_id = :project::uuid AND s.state_group <> 'triage'
