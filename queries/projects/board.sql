SELECT COALESCE((SELECT to_jsonb(b) || public_board(b) FROM deploy_boards b WHERE b.id::text = lower(:board) AND b.project_id = :project::uuid),
  jsonb_build_object('id', :board::text)) AS board
