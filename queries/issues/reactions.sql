SELECT (SELECT COALESCE(jsonb_agg(row_answer(to_jsonb(r)) ORDER BY r.created_at), '[]') FROM issue_reactions r WHERE r.issue_id = i.id) AS reactions
FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
