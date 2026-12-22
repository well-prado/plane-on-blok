-- The editor writes a description again in its own form when somebody opens it (`skip_activity`): that is
-- nobody's edit, and leaves no trace in who changed it, when, nor in its history.
-- A field the edit leaves out stays; a date, the estimate and the parent sent as null are cleared.
UPDATE issues i SET
  name = COALESCE(NULLIF(body ->> 'name', ''), i.name),
  description_html = COALESCE(body ->> 'description_html', i.description_html),
  description_stripped = COALESCE(strip_tags(body ->> 'description_html'), i.description_stripped),
  priority = COALESCE(NULLIF(body ->> 'priority', ''), i.priority),
  state_id = COALESCE(:state::uuid, i.state_id),
  parent_id = CASE WHEN body ?| ARRAY['parent_id', 'parent'] THEN :parent::uuid ELSE i.parent_id END,
  estimate_point = CASE WHEN body ? 'estimate_point' THEN NULLIF(body ->> 'estimate_point', '') ELSE i.estimate_point END,
  start_date = CASE WHEN body ? 'start_date' THEN NULLIF(body ->> 'start_date', '') ELSE i.start_date END,
  target_date = CASE WHEN body ? 'target_date' THEN NULLIF(body ->> 'target_date', '') ELSE i.target_date END,
  sort_order = COALESCE((body ->> 'sort_order')::float8, i.sort_order),
  completed_at = CASE WHEN :state::uuid IS NULL THEN i.completed_at
    ELSE (SELECT COALESCE(i.completed_at, NOW()) FROM states s WHERE s.id = :state::uuid AND s.state_group = 'completed') END,
  updated_by = CASE WHEN rewrite THEN i.updated_by ELSE :user::uuid END, updated_at = CASE WHEN rewrite THEN i.updated_at ELSE NOW() END,
  rewritten_at = CASE WHEN rewrite THEN NOW() ELSE i.rewritten_at END
FROM (SELECT b.body, b.body ->> 'skip_activity' = 'true' AND b.body ? 'description_html' AS rewrite FROM (SELECT :body::jsonb AS body) b) new
WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
RETURNING i.id
