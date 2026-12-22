-- Workspaces, their members and a person's profile, as Plane's web app reads them.

CREATE FUNCTION workspace_answer(w workspaces, member_role INT) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'id', w.id, 'slug', w.slug, 'name', w.name, 'role', member_role, 'owner', w.owner_id,
    'total_members', (SELECT COUNT(*) FROM workspace_members m WHERE m.workspace_id = w.id),
    'logo', w.logo_url, 'logo_url', w.logo_url, 'organization_size', w.organization_size, 'timezone', w.timezone,
    'background_color', w.background_color, 'created_by', w.owner_id, 'updated_by', w.owner_id,
    'created_at', plane_time(w.created_at), 'updated_at', plane_time(w.updated_at), 'deleted_at', NULL
  )
$$;

-- A view with the parts an edit names merged into it; a part it leaves out, or sends as null, stays.
CREATE FUNCTION merge_view_props(props JSONB, edit JSONB) RETURNS JSONB LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_build_object(
    'filters', now.props -> 'filters' || COALESCE(NULLIF(edit -> 'filters', 'null'), '{}'),
    'display_filters', now.props -> 'display_filters' || COALESCE(NULLIF(edit -> 'display_filters', 'null'), '{}'),
    'display_properties', now.props -> 'display_properties' || COALESCE(NULLIF(edit -> 'display_properties', 'null'), '{}')
  )
  FROM (SELECT default_view_props() || props AS props) now
$$;

CREATE FUNCTION workspace_view_answer(m workspace_members) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT default_view_props() || m.view_props || jsonb_build_object(
    'id', m.id, 'workspace', m.workspace_id, 'user', m.user_id, 'rich_filters', '{}'::jsonb,
    'created_at', plane_time(m.created_at), 'updated_at', plane_time(m.updated_at), 'deleted_at', NULL
  )
$$;

-- The port keeps no billing, mobile or changelog settings: the web app gets Plane's defaults for them.
CREATE FUNCTION profile_answer(p user_profiles) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'id', p.id, 'user', p.user_id, 'theme', p.theme, 'role', p.role, 'use_case', p.use_case, 'language', p.language,
    'background_color', p.background_color, 'last_workspace_id', p.last_workspace_id, 'is_onboarded', p.is_onboarded,
    'onboarding_step', p.onboarding_step, 'is_tour_completed', p.is_tour_completed, 'is_app_rail_docked', p.is_app_rail_docked,
    'created_at', plane_time(p.created_at), 'updated_at', plane_time(p.updated_at)
  ) || '{
    "billing_address": null, "billing_address_country": "US", "has_billing_address": false, "company_name": "",
    "notification_view_mode": "full", "is_smooth_cursor_enabled": false, "start_of_the_week": 0, "goals": {},
    "is_mobile_onboarded": true, "mobile_timezone_auto_set": false,
    "mobile_onboarding_step": {"workspace_join": true, "profile_complete": true, "workspace_create": true},
    "is_navigation_tour_completed": true, "has_marketing_email_consent": false, "is_subscribed_to_changelog": false,
    "product_tour": {"pages": false, "cycles": false, "intake": false, "modules": false, "work_items": false}
  }'::jsonb
$$;
