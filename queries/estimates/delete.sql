DELETE FROM estimates e WHERE e.id::text = lower(:estimate) AND e.project_id = :project::uuid
