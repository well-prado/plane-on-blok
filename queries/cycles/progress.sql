-- A cycle whose unfinished work moved on answers with the numbers it had then.
SELECT CASE WHEN c.progress_snapshot = '{}' THEN work_progress(cycle_items(c.id)) ELSE c.progress_snapshot - 'distribution' - 'estimate_distribution' END AS progress
FROM cycles c WHERE c.id::text = lower(:cycle) AND c.project_id = :project::uuid
