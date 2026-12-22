-- The project stops using an estimate that is about to go.
UPDATE projects p SET estimate_id = NULL WHERE p.id = :project::uuid AND p.estimate_id::text = lower(:estimate)
