UPDATE modules m SET
  name = COALESCE(NULLIF(new.body ->> 'name', ''), m.name),
  description = COALESCE(new.body ->> 'description', m.description),
  description_text = CASE WHEN new.body ? 'description_text' THEN NULLIF(new.body -> 'description_text', 'null') ELSE m.description_text END,
  description_html = CASE WHEN new.body ? 'description_html' THEN NULLIF(new.body -> 'description_html', 'null') ELSE m.description_html END,
  status = COALESCE(NULLIF(new.body ->> 'status', ''), m.status),
  start_date = edited_day(new.body, 'start_date', m.start_date),
  target_date = edited_day(new.body, 'target_date', m.target_date),
  lead_id = CASE WHEN new.body ? 'lead_id' THEN (
    SELECT w.user_id FROM workspace_members w WHERE w.workspace_id = m.workspace_id AND w.user_id::text = lower(new.body ->> 'lead_id')) ELSE m.lead_id END,
  sort_order = COALESCE((new.body ->> 'sort_order')::float8, m.sort_order),
  view_props = edited_object(new.body, 'view_props', m.view_props),
  logo_props = edited_object(new.body, 'logo_props', m.logo_props),
  updated_by = :user::uuid, updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE m.id::text = lower(:module) AND m.project_id = :project::uuid
RETURNING m.id
