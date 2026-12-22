SELECT EXISTS (SELECT 1 FROM deploy_boards WHERE anchor = :anchor::text AND project_id <> :project::uuid) AS taken
