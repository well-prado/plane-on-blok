DELETE FROM estimate_points p USING estimates e WHERE p.id::text = lower(:point) AND p.estimate_id = e.id AND e.id::text = lower(:estimate) AND e.project_id = :project::uuid RETURNING p.key
