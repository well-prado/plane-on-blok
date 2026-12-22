-- Puts what a cycle left unfinished into another cycle; cycles/drop-unfinished then takes it out of the first.
INSERT INTO cycle_issues (cycle_id, issue_id)
SELECT :target::uuid, x.issue_id
FROM cycle_issues x JOIN issues i ON i.id = x.issue_id JOIN states s ON s.id = i.state_id
WHERE x.cycle_id::text = lower(:cycle) AND i.project_id = :project::uuid AND s.state_group NOT IN ('completed', 'cancelled')
ON CONFLICT DO NOTHING
