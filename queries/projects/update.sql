-- Changes what the body names; a field it leaves out stays. The people, the state and the estimate can
-- be cleared with null.
UPDATE projects p SET
  name = COALESCE(NULLIF(new.body ->> 'name', ''), p.name),
  identifier = COALESCE(NULLIF(upper(btrim(new.body ->> 'identifier')), ''), p.identifier),
  description = COALESCE(new.body ->> 'description', p.description),
  network = COALESCE((new.body ->> 'network')::int, p.network),
  logo_props = COALESCE(NULLIF(new.body -> 'logo_props', 'null'), p.logo_props),
  cycle_view = COALESCE((new.body ->> 'cycle_view')::boolean, p.cycle_view),
  module_view = COALESCE((new.body ->> 'module_view')::boolean, p.module_view),
  issue_views_view = COALESCE((new.body ->> 'issue_views_view')::boolean, p.issue_views_view),
  page_view = COALESCE((new.body ->> 'page_view')::boolean, p.page_view),
  inbox_view = COALESCE((new.body ->> 'inbox_view')::boolean, (new.body ->> 'intake_view')::boolean, p.inbox_view),
  guest_view_all_features = COALESCE((new.body ->> 'guest_view_all_features')::boolean, p.guest_view_all_features),
  archive_in = COALESCE((new.body ->> 'archive_in')::int, p.archive_in),
  close_in = COALESCE((new.body ->> 'close_in')::int, p.close_in),
  timezone = COALESCE(NULLIF(new.body ->> 'timezone', ''), p.timezone),
  project_lead = CASE WHEN new.body ? 'project_lead' THEN NULLIF(new.body ->> 'project_lead', '')::uuid ELSE p.project_lead END,
  default_assignee = CASE WHEN new.body ? 'default_assignee' THEN NULLIF(new.body ->> 'default_assignee', '')::uuid ELSE p.default_assignee END,
  default_state = CASE WHEN new.body ? 'default_state' THEN (SELECT s.id FROM states s WHERE s.id::text = new.body ->> 'default_state' AND s.project_id = p.id) ELSE p.default_state END,
  estimate_id = CASE WHEN new.body ? 'estimate' THEN (SELECT e.id FROM estimates e WHERE e.id::text = new.body ->> 'estimate' AND e.project_id = p.id) ELSE p.estimate_id END,
  cover_image = edited_image(new.body, 'cover_image_url', p.cover_image),
  updated_by = :user::uuid, updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE p.id = :project::uuid
RETURNING project_for(p, :user::uuid, :role::int) AS project
