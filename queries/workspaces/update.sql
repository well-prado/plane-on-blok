UPDATE workspaces w SET
  name = COALESCE(new.body ->> 'name', w.name),
  organization_size = COALESCE(new.body ->> 'organization_size', w.organization_size),
  timezone = COALESCE(new.body ->> 'timezone', w.timezone),
  logo_url = edited_image(new.body, 'logo_url', w.logo_url),
  updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE w.id = :workspace::uuid
RETURNING workspace_answer(w, :role::int) AS workspace
