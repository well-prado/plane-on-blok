SELECT COALESCE(jsonb_agg(label_answer(l) ORDER BY l.sort_order, l.created_at), '[]') AS labels
FROM labels l WHERE l.workspace_id = :workspace::uuid
