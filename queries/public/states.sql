SELECT s.id, s.name, s.color, s.state_group AS "group", s.sequence
FROM states s JOIN deploy_boards b ON b.project_id = s.project_id
WHERE b.anchor = :anchor AND s.state_group <> 'triage'
ORDER BY s.sequence
