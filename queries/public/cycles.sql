SELECT c.id, c.name
FROM cycles c JOIN deploy_boards b ON b.project_id = c.project_id
WHERE b.anchor = :anchor AND c.archived_at IS NULL
ORDER BY c.sort_order, c.name
