INSERT INTO issue_reactions AS r (id, issue_id, actor_id, reaction)
SELECT gen_random_uuid(), i.id, :user::uuid, COALESCE(NULLIF(:body::jsonb ->> 'reaction', ''), '1f44d')
FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
ON CONFLICT (issue_id, actor_id, reaction) DO UPDATE SET reaction = EXCLUDED.reaction
RETURNING r.id, r.issue_id, r.actor_id, r.reaction, plane_time(r.created_at) AS created_at
