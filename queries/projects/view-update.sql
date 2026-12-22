UPDATE project_members m SET view_props = merge_view_props(m.view_props, new.body), sort_order = COALESCE((new.body ->> 'sort_order')::float8, m.sort_order),
  preferences = m.preferences || COALESCE(NULLIF(new.body -> 'preferences', 'null'), '{}'), updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE m.project_id = :project::uuid AND m.user_id = :user::uuid
RETURNING project_view_answer(m) AS view
