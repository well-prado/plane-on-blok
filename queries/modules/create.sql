INSERT INTO modules (id, project_id, workspace_id, name, description, description_text, description_html, status, start_date, target_date, lead_id, created_by, updated_by,
  sort_order, view_props, logo_props)
SELECT gen_random_uuid(), :project::uuid, :workspace::uuid, COALESCE(NULLIF(body ->> 'name', ''), 'Module'), COALESCE(body ->> 'description', ''),
  NULLIF(body -> 'description_text', 'null'), NULLIF(body -> 'description_html', 'null'), COALESCE(NULLIF(body ->> 'status', ''), 'planned'),
  plane_day(body ->> 'start_date')::text, plane_day(body ->> 'target_date')::text, (
    SELECT w.user_id FROM workspace_members w WHERE w.workspace_id = :workspace::uuid AND w.user_id::text = lower(COALESCE(body ->> 'lead_id', body ->> 'lead'))
  ), :user::uuid, :user::uuid, COALESCE((SELECT MIN(x.sort_order) - 10000 FROM modules x WHERE x.project_id = :project::uuid), 65535),
  edited_object(body, 'view_props', '{}'), edited_object(body, 'logo_props', '{}')
FROM (SELECT :body::jsonb AS body) new
RETURNING id
