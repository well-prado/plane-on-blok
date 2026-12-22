UPDATE states s SET is_default = s.id::text = lower(:state)
WHERE s.project_id = :project::uuid AND EXISTS (SELECT 1 FROM states x WHERE x.id::text = lower(:state) AND x.project_id = s.project_id)
