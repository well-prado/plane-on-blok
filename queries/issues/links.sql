SELECT (SELECT COALESCE(jsonb_agg(row_answer(to_jsonb(l)) ORDER BY l.created_at DESC), '[]') FROM issue_links l WHERE l.issue_id = i.id) AS links
FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
