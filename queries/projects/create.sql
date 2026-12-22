-- `states-default` gives the project its states and `member-ensure` its members, in the same transaction.
INSERT INTO projects AS p (id, workspace_id, identifier, name, description, network, project_lead, logo_props, cover_image, cycle_view, module_view, issue_views_view,
  page_view, inbox_view, timezone, default_assignee, created_by)
SELECT gen_random_uuid(), :workspace::uuid, identifier, COALESCE(NULLIF(body ->> 'name', ''), identifier), COALESCE(body ->> 'description', ''),
  COALESCE((body ->> 'network')::int, 2), COALESCE(NULLIF(body ->> 'project_lead', '')::uuid, :user::uuid), COALESCE(NULLIF(body -> 'logo_props', 'null'), '{}'),
  edited_image(body, 'cover_image_url', NULL), COALESCE((body ->> 'cycle_view')::boolean, TRUE), COALESCE((body ->> 'module_view')::boolean, TRUE),
  COALESCE((body ->> 'issue_views_view')::boolean, TRUE), COALESCE((body ->> 'page_view')::boolean, TRUE), COALESCE((body ->> 'inbox_view')::boolean, TRUE),
  COALESCE(NULLIF(body ->> 'timezone', ''), 'UTC'), NULLIF(body ->> 'default_assignee', '')::uuid, :user::uuid
FROM (SELECT :body::jsonb AS body, upper(btrim(:body::jsonb ->> 'identifier')) AS identifier) new
RETURNING p.id, p.project_lead
