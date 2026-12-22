DELETE FROM deploy_boards WHERE id::text = lower(:board) AND project_id = :project::uuid
