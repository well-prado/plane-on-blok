SELECT public_board(b) AS board
FROM deploy_boards b JOIN projects p ON p.id = b.project_id AND p.archived_at IS NULL
WHERE b.anchor = :anchor
