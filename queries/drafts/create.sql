-- The state is the asked one when the project has it, else the one new work items start in.
INSERT INTO issues AS i (id, project_id, workspace_id, sequence_id, name, description_html, description_stripped, priority, state_id, parent_id, estimate_point, start_date, target_date,
  draft_links, is_draft, created_by, updated_by)
SELECT gen_random_uuid(), :project::uuid, :workspace::uuid, :number::int, COALESCE(body ->> 'name', ''), COALESCE(NULLIF(body ->> 'description_html', ''), '<p></p>'),
  strip_tags(COALESCE(body ->> 'description_html', '')), COALESCE(NULLIF(body ->> 'priority', ''), 'none'), :state::uuid, :parent::uuid, NULLIF(body ->> 'estimate_point', ''),
  NULLIF(body ->> 'start_date', ''), NULLIF(body ->> 'target_date', ''),
  jsonb_build_object('cycle_id', NULLIF(body ->> 'cycle_id', ''), 'module_ids', COALESCE(NULLIF(body -> 'module_ids', 'null'), '[]')), TRUE, :user::uuid, :user::uuid
FROM (SELECT :body::jsonb AS body) new
RETURNING i.id
