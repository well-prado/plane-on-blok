DELETE FROM labels WHERE id::text = lower(:label) AND project_id = :project::uuid
