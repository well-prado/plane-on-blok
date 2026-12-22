-- The work items a cycle left unfinished.
SELECT COALESCE(jsonb_agg(i.id), '[]') AS items
FROM cycles c, counted_issues(cycle_items(c.id)) i JOIN states s ON s.id = i.state_id
WHERE c.id::text = lower(:cycle) AND c.project_id = :project::uuid AND s.state_group NOT IN ('completed', 'cancelled')
