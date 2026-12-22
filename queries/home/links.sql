SELECT COALESCE(jsonb_agg(quick_link_answer(q) ORDER BY q.created_at DESC), '[]') AS links
FROM quick_links q WHERE q.workspace_id = :workspace::uuid AND q.owner_id = :user::uuid
