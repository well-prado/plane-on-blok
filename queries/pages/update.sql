-- No row when the page is locked and the edit does not unlock it. Only its owner changes who sees it.
UPDATE pages p SET name = COALESCE(new.body ->> 'name', p.name), description_html = COALESCE(new.body ->> 'description_html', p.description_html),
  is_locked = COALESCE((new.body ->> 'is_locked')::boolean, p.is_locked), color = COALESCE(new.body ->> 'color', p.color),
  access = CASE WHEN p.owned_by = :user::uuid THEN COALESCE((new.body ->> 'access')::int, p.access) ELSE p.access END,
  parent_id = CASE WHEN new.body ? 'parent' THEN (
    SELECT x.id FROM pages x WHERE x.id::text = lower(new.body ->> 'parent') AND x.project_id = p.project_id AND x.id <> p.id) ELSE p.parent_id END,
  logo_props = edited_object(new.body, 'logo_props', p.logo_props), view_props = edited_object(new.body, 'view_props', p.view_props),
  updated_by = :user::uuid, updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid AND can_see(p, :user::uuid) AND (NOT p.is_locked OR new.body ->> 'is_locked' = 'false')
RETURNING p.id
