UPDATE user_profiles p SET
  theme = COALESCE(NULLIF(new.body -> 'theme', 'null'), p.theme),
  is_onboarded = COALESCE((new.body ->> 'is_onboarded')::boolean, p.is_onboarded),
  is_tour_completed = COALESCE((new.body ->> 'is_tour_completed')::boolean, p.is_tour_completed),
  is_app_rail_docked = COALESCE((new.body ->> 'is_app_rail_docked')::boolean, p.is_app_rail_docked),
  onboarding_step = COALESCE(NULLIF(new.body -> 'onboarding_step', 'null'), p.onboarding_step),
  last_workspace_id = COALESCE((new.body ->> 'last_workspace_id')::uuid, p.last_workspace_id),
  role = COALESCE(new.body ->> 'role', p.role),
  use_case = COALESCE(new.body ->> 'use_case', p.use_case),
  language = COALESCE(new.body ->> 'language', p.language),
  background_color = COALESCE(new.body ->> 'background_color', p.background_color),
  settings = p.settings || known_settings(new.body, default_profile_settings()),
  updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE p.user_id = :user::uuid
RETURNING profile_answer(p) AS profile
