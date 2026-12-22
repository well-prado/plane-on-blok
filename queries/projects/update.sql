-- Changes what the body names; a field it leaves out, or sends as null, stays (a null cover is removed).
UPDATE projects p SET
  name = COALESCE(new.body ->> 'name', p.name),
  description = COALESCE(new.body ->> 'description', p.description),
  cycle_view = COALESCE((new.body ->> 'cycle_view')::boolean, p.cycle_view),
  module_view = COALESCE((new.body ->> 'module_view')::boolean, p.module_view),
  issue_views_view = COALESCE((new.body ->> 'issue_views_view')::boolean, p.issue_views_view),
  page_view = COALESCE((new.body ->> 'page_view')::boolean, p.page_view),
  inbox_view = COALESCE((new.body ->> 'inbox_view')::boolean, p.inbox_view),
  default_state = COALESCE((new.body ->> 'default_state')::uuid, p.default_state),
  cover_image = edited_image(new.body, 'cover_image_url', p.cover_image),
  updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE p.id = :project::uuid
RETURNING project_answer(p, :role::int) AS project
