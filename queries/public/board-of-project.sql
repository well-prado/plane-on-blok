-- The anchor is the share link: only the project's members may look it up by project id.
SELECT public_board(b) AS board
FROM deploy_boards b
JOIN workspaces w ON w.id = b.workspace_id AND w.slug = :slug
JOIN project_members m ON m.project_id = b.project_id AND m.user_id = :actor::uuid
WHERE b.project_id = :project::uuid
