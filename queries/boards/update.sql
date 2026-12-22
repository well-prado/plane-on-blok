UPDATE deploy_boards b SET
  is_comments_enabled = COALESCE((new.body ->> 'is_comments_enabled')::boolean, b.is_comments_enabled),
  is_reactions_enabled = COALESCE((new.body ->> 'is_reactions_enabled')::boolean, b.is_reactions_enabled),
  is_votes_enabled = COALESCE((new.body ->> 'is_votes_enabled')::boolean, b.is_votes_enabled),
  view_props = COALESCE(board_layouts(new.body -> 'view_props'), b.view_props),
  updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE b.id::text = lower(:board) AND b.project_id = :project::uuid
RETURNING public_board(b) AS board
