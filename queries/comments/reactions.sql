SELECT r.id, r.comment_id AS comment, r.actor_id AS actor, r.reaction, plane_time(r.created_at) AS created_at, u.display_name
FROM comment_reactions r JOIN issue_comments c ON c.id = r.comment_id JOIN users u ON u.id = r.actor_id
WHERE c.id::text = lower(:comment) AND c.project_id = :project::uuid
ORDER BY r.created_at
