INSERT INTO comment_reactions AS r (id, comment_id, actor_id, reaction)
SELECT gen_random_uuid(), c.id, :user::uuid, :reaction
FROM issue_comments c WHERE c.id::text = lower(:comment) AND c.project_id = :project::uuid
ON CONFLICT (comment_id, actor_id, reaction) DO UPDATE SET reaction = EXCLUDED.reaction
RETURNING r.id, r.comment_id AS comment, r.actor_id AS actor, r.reaction, plane_time(r.created_at) AS created_at, (SELECT u.display_name FROM users u WHERE u.id = r.actor_id) AS display_name
