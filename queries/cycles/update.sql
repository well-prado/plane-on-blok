-- Of a cycle that ended only the place in the list changes.
UPDATE cycles c SET
  name = COALESCE(NULLIF(new.body ->> 'name', ''), c.name),
  description = COALESCE(new.body ->> 'description', c.description),
  start_date = edited_day(new.body, 'start_date', c.start_date),
  end_date = edited_day(new.body, 'end_date', c.end_date),
  sort_order = COALESCE((new.body ->> 'sort_order')::float8, c.sort_order),
  view_props = edited_object(new.body, 'view_props', c.view_props),
  logo_props = edited_object(new.body, 'logo_props', c.logo_props),
  updated_by = :user::uuid, updated_at = NOW()
FROM (
  SELECT x.id, CASE WHEN cycle_ended(x) THEN jsonb_build_object('sort_order', :body::jsonb -> 'sort_order') ELSE :body::jsonb END AS body
  FROM cycles x WHERE x.id::text = lower(:cycle) AND x.project_id = :project::uuid
) new
WHERE c.id = new.id
RETURNING cycle_answer(c, :user::uuid) AS cycle
