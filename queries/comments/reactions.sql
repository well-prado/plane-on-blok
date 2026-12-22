SELECT COALESCE(jsonb_agg(comment_reaction_answer(r) ORDER BY r.created_at), '[]') AS reactions
FROM comment_reactions r JOIN issue_comments c ON c.id = r.comment_id
WHERE c.id::text = lower(:comment) AND c.project_id = :project::uuid
