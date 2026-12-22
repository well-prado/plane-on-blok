UPDATE workspace_members m SET view_props = merge_view_props(m.view_props, new.body), updated_at = NOW(),
  preferences = m.preferences || jsonb_build_object(
    'rich_filters', COALESCE(NULLIF(new.body -> 'rich_filters', 'null'), m.preferences -> 'rich_filters', '{}'),
    'navigation', COALESCE(m.preferences -> 'navigation', '{}')
      || known_settings(new.body, '{"navigation_project_limit": 10, "navigation_control_preference": "ACCORDION"}'))
FROM (SELECT :body::jsonb AS body) new
WHERE m.workspace_id = :workspace::uuid AND m.user_id = :user::uuid
RETURNING workspace_view_answer(m) AS view
