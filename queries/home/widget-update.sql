-- One widget shown, hidden or moved; no row when there is no such widget.
UPDATE workspace_members m SET updated_at = NOW(), preferences = jsonb_set(m.preferences || jsonb_build_object('home', COALESCE(m.preferences -> 'home', '{}')),
  ARRAY['home', h.key], COALESCE(m.preferences #> ARRAY['home', h.key], '{}') || known_settings(:body::jsonb, '{"is_enabled": true, "sort_order": 0, "config": {}}'))
FROM home_widgets('{}') h
WHERE m.workspace_id = :workspace::uuid AND m.user_id = :user::uuid AND h.key = :key
RETURNING (SELECT now.answer - 'config' FROM home_widgets(m.preferences) now WHERE now.key = h.key) AS widget
