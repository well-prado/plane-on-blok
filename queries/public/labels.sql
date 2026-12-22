SELECT l.id, l.name, l.color, l.parent_id AS parent
FROM labels l JOIN deploy_boards b ON b.project_id = l.project_id
WHERE b.anchor = :anchor
ORDER BY l.sort_order, l.name
