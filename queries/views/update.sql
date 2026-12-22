UPDATE issue_views v SET
  name = COALESCE(NULLIF(body ->> 'name', ''), v.name),
  description = COALESCE(body ->> 'description', v.description),
  filters = edited_object(body, 'filters', v.filters),
  rich_filters = edited_object(body, 'rich_filters', v.rich_filters),
  display_filters = edited_object(body, 'display_filters', v.display_filters),
  display_properties = edited_object(body, 'display_properties', v.display_properties),
  logo_props = edited_object(body, 'logo_props', v.logo_props),
  access = COALESCE((body ->> 'access')::int, v.access),
  sort_order = COALESCE((body ->> 'sort_order')::float8, v.sort_order),
  updated_by = :user::uuid, updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE v.id::text = lower(:view) AND v.workspace_id = :workspace::uuid AND v.owned_by = :user::uuid AND NOT v.is_locked
RETURNING view_answer(v, :user::uuid) AS view
