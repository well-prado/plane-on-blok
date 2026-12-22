INSERT INTO issue_views AS v (id, project_id, workspace_id, name, description, filters, display_filters, display_properties, owned_by, created_by)
SELECT gen_random_uuid(), :project::uuid, :workspace::uuid, COALESCE(NULLIF(body ->> 'name', ''), 'View'), COALESCE(body ->> 'description', ''),
  COALESCE(NULLIF(body -> 'filters', 'null'), '{}'), COALESCE(NULLIF(body -> 'display_filters', 'null'), '{}'),
  COALESCE(NULLIF(body -> 'display_properties', 'null'), '{}'), :user::uuid, :user::uuid
FROM (SELECT :body::jsonb AS body) new
RETURNING row_answer(to_jsonb(v)) AS view
