SELECT h.answer AS widget FROM workspace_members m, home_widgets(m.preferences) h
WHERE m.workspace_id = :workspace::uuid AND m.user_id = :user::uuid AND h.key = :key
