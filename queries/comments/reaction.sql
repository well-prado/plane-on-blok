-- Who reacted this way first.
SELECT comment_reaction_answer(r) AS reaction
FROM comment_reactions r JOIN issue_comments c ON c.id = r.comment_id
WHERE c.id::text = lower(:comment) AND c.project_id = :project::uuid AND r.reaction = :reaction
ORDER BY r.created_at LIMIT 1
