INSERT INTO pages AS p (id, project_id, workspace_id, name, description_html, color, access, owned_by, created_by)
SELECT gen_random_uuid(), :project::uuid, :workspace::uuid, COALESCE(NULLIF(body ->> 'name', ''), 'Untitled'),
  COALESCE(NULLIF(body ->> 'description_html', ''), '<p></p>'), COALESCE(NULLIF(body ->> 'color', ''), '#3B82F6'),
  COALESCE((body ->> 'access')::int, 0), :user::uuid, :user::uuid
FROM (SELECT :body::jsonb AS body) new
RETURNING page_answer(p) AS page
