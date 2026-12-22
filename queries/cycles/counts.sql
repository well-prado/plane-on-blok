SELECT cycle_counts(c.id) AS counts
FROM cycles c WHERE c.id::text = lower(:cycle) AND c.project_id = :project::uuid
