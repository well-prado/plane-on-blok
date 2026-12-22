-- A new work item goes on top of its column with a place of its own: a card dropped between two takes
-- the middle of their sort_order, so work items that share one could not be told apart.
INSERT INTO issues (id, project_id, workspace_id, sequence_id, name, description_html, description_stripped, priority, state_id, parent_id,
  estimate_point, start_date, target_date, sort_order, is_draft, completed_at, created_by, updated_by)
SELECT gen_random_uuid(), :project::uuid, :workspace::uuid, :number::int, COALESCE(NULLIF(body ->> 'name', ''), 'Untitled'), html, strip_tags(html),
  COALESCE(NULLIF(body ->> 'priority', ''), 'none'), :state::uuid, :parent::uuid,
  NULLIF(body ->> 'estimate_point', ''), NULLIF(body ->> 'start_date', ''), NULLIF(body ->> 'target_date', ''),
  COALESCE((body ->> 'sort_order')::float8, (SELECT MIN(i.sort_order) - 10000 FROM issues i WHERE i.state_id = :state::uuid), 65535),
  COALESCE((body ->> 'is_draft')::boolean, FALSE), (SELECT NOW() FROM states s WHERE s.id = :state::uuid AND s.state_group = 'completed'), :user::uuid, :user::uuid
FROM (SELECT :body::jsonb AS body, COALESCE(NULLIF(:body::jsonb ->> 'description_html', ''), '<p></p>') AS html) new
RETURNING id
