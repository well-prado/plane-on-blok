UPDATE stickies s SET updated_at = NOW(),
  name = COALESCE(new.body ->> 'name', s.name),
  description_html = COALESCE(new.body ->> 'description_html', s.description_html),
  description = COALESCE(NULLIF(new.body -> 'description', 'null'), s.description),
  color = CASE WHEN new.body ? 'color' THEN new.body ->> 'color' ELSE s.color END,
  background_color = CASE WHEN new.body ? 'background_color' THEN new.body ->> 'background_color' ELSE s.background_color END,
  logo_props = COALESCE(NULLIF(new.body -> 'logo_props', 'null'), s.logo_props),
  sort_order = COALESCE((new.body ->> 'sort_order')::float8, s.sort_order)
FROM (SELECT :body::jsonb AS body) new
WHERE s.id::text = lower(:sticky) AND s.workspace_id = :workspace::uuid AND s.owner_id = :user::uuid
RETURNING sticky_answer(s) AS sticky
