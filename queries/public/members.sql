SELECT m.id, m.user_id AS member, u.display_name AS member__display_name, u.avatar AS member__avatar
FROM project_members m JOIN deploy_boards b ON b.project_id = m.project_id JOIN users u ON u.id = m.user_id
WHERE b.anchor = :anchor
ORDER BY u.display_name
