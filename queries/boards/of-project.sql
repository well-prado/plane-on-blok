SELECT COALESCE((SELECT public_board(b) FROM deploy_boards b WHERE b.project_id = :project::uuid), '{}') AS board
