-- The handlers' own Postgres client stored a JSON text bound as `$n::jsonb` as a JSON string
-- ("{\"filters\": ..}") instead of the object it holds, so clients got text where they expect an
-- object. This unwraps those values; an object or array already stored right is left alone.
UPDATE deploy_boards SET view_props = (view_props #>> '{}')::jsonb
  WHERE jsonb_typeof(view_props) = 'string' AND (view_props #>> '{}') ~ '^[{[]';
UPDATE estimates SET points = (points #>> '{}')::jsonb
  WHERE jsonb_typeof(points) = 'string' AND (points #>> '{}') ~ '^[{[]';
UPDATE exporter_history SET project_ids = (project_ids #>> '{}')::jsonb
  WHERE jsonb_typeof(project_ids) = 'string' AND (project_ids #>> '{}') ~ '^[{[]';
UPDATE issue_views SET display_filters = (display_filters #>> '{}')::jsonb
  WHERE jsonb_typeof(display_filters) = 'string' AND (display_filters #>> '{}') ~ '^[{[]';
UPDATE issue_views SET display_properties = (display_properties #>> '{}')::jsonb
  WHERE jsonb_typeof(display_properties) = 'string' AND (display_properties #>> '{}') ~ '^[{[]';
UPDATE issue_views SET filters = (filters #>> '{}')::jsonb
  WHERE jsonb_typeof(filters) = 'string' AND (filters #>> '{}') ~ '^[{[]';
UPDATE notifications SET data = (data #>> '{}')::jsonb
  WHERE jsonb_typeof(data) = 'string' AND (data #>> '{}') ~ '^[{[]';
UPDATE plane_parity_records SET payload = (payload #>> '{}')::jsonb
  WHERE jsonb_typeof(payload) = 'string' AND (payload #>> '{}') ~ '^[{[]';
UPDATE project_members SET default_props = (default_props #>> '{}')::jsonb
  WHERE jsonb_typeof(default_props) = 'string' AND (default_props #>> '{}') ~ '^[{[]';
UPDATE project_members SET view_props = (view_props #>> '{}')::jsonb
  WHERE jsonb_typeof(view_props) = 'string' AND (view_props #>> '{}') ~ '^[{[]';
UPDATE projects SET logo_props = (logo_props #>> '{}')::jsonb
  WHERE jsonb_typeof(logo_props) = 'string' AND (logo_props #>> '{}') ~ '^[{[]';
UPDATE user_profiles SET onboarding_step = (onboarding_step #>> '{}')::jsonb
  WHERE jsonb_typeof(onboarding_step) = 'string' AND (onboarding_step #>> '{}') ~ '^[{[]';
UPDATE user_profiles SET theme = (theme #>> '{}')::jsonb
  WHERE jsonb_typeof(theme) = 'string' AND (theme #>> '{}') ~ '^[{[]';
UPDATE workspace_members SET default_props = (default_props #>> '{}')::jsonb
  WHERE jsonb_typeof(default_props) = 'string' AND (default_props #>> '{}') ~ '^[{[]';
UPDATE workspace_members SET issue_props = (issue_props #>> '{}')::jsonb
  WHERE jsonb_typeof(issue_props) = 'string' AND (issue_props #>> '{}') ~ '^[{[]';
UPDATE workspace_members SET view_props = (view_props #>> '{}')::jsonb
  WHERE jsonb_typeof(view_props) = 'string' AND (view_props #>> '{}') ~ '^[{[]';
