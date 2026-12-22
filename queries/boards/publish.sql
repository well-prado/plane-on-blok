-- Publishing again keeps the link it has.
INSERT INTO deploy_boards AS b (id, workspace_id, project_id, anchor, is_comments_enabled, is_reactions_enabled, is_votes_enabled, view_props)
SELECT gen_random_uuid(), :workspace::uuid, :project::uuid, COALESCE(NULLIF(body ->> 'anchor', ''), replace(gen_random_uuid()::text, '-', '')),
  COALESCE((body ->> 'is_comments_enabled')::boolean, TRUE), COALESCE((body ->> 'is_reactions_enabled')::boolean, TRUE),
  COALESCE((body ->> 'is_votes_enabled')::boolean, TRUE), COALESCE(board_layouts(body -> 'view_props'), '{}')
FROM (SELECT :body::jsonb AS body) new
ON CONFLICT (project_id) DO UPDATE SET is_comments_enabled = EXCLUDED.is_comments_enabled, is_reactions_enabled = EXCLUDED.is_reactions_enabled,
  is_votes_enabled = EXCLUDED.is_votes_enabled, view_props = EXCLUDED.view_props, updated_at = NOW()
RETURNING public_board(b) AS board
