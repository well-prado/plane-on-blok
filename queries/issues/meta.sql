SELECT i.sequence_id, p.identifier AS project_identifier FROM issues i JOIN projects p ON p.id = i.project_id WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
