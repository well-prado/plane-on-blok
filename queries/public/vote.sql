INSERT INTO issue_votes (id, issue_id, actor_id, vote)
SELECT gen_random_uuid(), i.id, :actor::uuid, :vote::int FROM board_issues i
WHERE i.anchor = :anchor AND i.id = :issue::uuid AND i.is_votes_enabled
ON CONFLICT (issue_id, actor_id) DO UPDATE SET vote = EXCLUDED.vote
RETURNING id, issue_id AS issue, actor_id AS actor, vote, created_at
