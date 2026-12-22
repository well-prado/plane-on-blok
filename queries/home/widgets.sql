SELECT jsonb_agg(h.answer ORDER BY h.answer -> 'sort_order') AS widgets
FROM workspace_members m, home_widgets(m.preferences) h WHERE m.workspace_id = :workspace::uuid AND m.user_id = :user::uuid
