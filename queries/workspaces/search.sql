-- What of a workspace has the text in its name, or is the work item it names (CORE-12), among what the
-- caller may see: everywhere, or in one project when the address says so (`workspace_search` false).
WITH asked AS (
  SELECT COALESCE(NULLIF(q ->> 'search', ''), q ->> 'q') AS text, CASE WHEN q ->> 'workspace_search' = 'false' THEN lower(q ->> 'project_id') END AS project FROM (SELECT :query::jsonb AS q) x
), seen AS (
  SELECT p.*, w.slug FROM asked, projects_of(:workspace::uuid, :user::uuid) p JOIN workspaces w ON w.id = p.workspace_id WHERE asked.project IS NULL OR p.id::text = asked.project
), hit AS (
  SELECT CASE WHEN s.state_group = 'triage' THEN 'intake' ELSE 'issue' END AS kind, i.updated_at AS at, jsonb_build_object('id', i.id, 'name', i.name, 'sequence_id', i.sequence_id, 'project_id', p.id,
    'project__identifier', p.identifier, 'workspace__slug', p.slug, 'workspace_id', p.workspace_id, 'priority', i.priority, 'state_id', i.state_id) AS found
  FROM asked, seen p JOIN issues i ON i.project_id = p.id JOIN states s ON s.id = i.state_id
  WHERE i.archived_at IS NULL AND NOT i.is_draft AND issue_found(i, p.identifier, asked.text) AND may_see_issue(i, :user::uuid)
  UNION ALL SELECT 'project', p.updated_at, jsonb_build_object('id', p.id, 'name', p.name, 'identifier', p.identifier, 'workspace__slug', w.slug)
  FROM asked, projects p JOIN workspaces w ON w.id = p.workspace_id
  WHERE p.workspace_id = :workspace::uuid AND p.archived_at IS NULL AND has_words(asked.text, p.name, p.identifier)
    AND ((p.network = 2 AND :role::int > 5) OR :role::int = 20 OR EXISTS (SELECT 1 FROM project_members m WHERE m.project_id = p.id AND m.user_id = :user::uuid))
  UNION ALL SELECT 'page', g.updated_at, jsonb_build_object('id', g.id, 'name', g.name, 'project_ids', jsonb_build_array(p.id), 'project_identifiers', jsonb_build_array(p.identifier), 'workspace__slug', p.slug)
  FROM asked, seen p JOIN pages g ON g.project_id = p.id WHERE g.archived_at IS NULL AND (g.access = 0 OR g.owned_by = :user::uuid) AND has_words(asked.text, g.name)
  UNION ALL SELECT t.kind, t.updated_at, jsonb_build_object('id', t.id, 'name', t.name, 'project_id', p.id, 'project__identifier', p.identifier, 'workspace__slug', p.slug)
  FROM asked, seen p JOIN (
    SELECT 'cycle' AS kind, id, name, project_id, updated_at FROM cycles
    UNION ALL SELECT 'module', id, name, project_id, updated_at FROM modules
    UNION ALL SELECT 'issue_view', id, name, project_id, updated_at FROM issue_views
  ) t ON t.project_id = p.id WHERE has_words(asked.text, t.name)
  UNION ALL SELECT 'workspace', w.updated_at, jsonb_build_object('id', w.id, 'name', w.name, 'slug', w.slug)
  FROM asked, workspaces w WHERE has_words(asked.text, w.name) AND asked.text <> '' AND EXISTS (SELECT 1 FROM workspace_members m WHERE m.workspace_id = w.id AND m.user_id = :user::uuid)
), ranked AS (
  SELECT hit.*, ROW_NUMBER() OVER (PARTITION BY kind ORDER BY at DESC) AS place FROM hit
)
SELECT jsonb_object_agg(k.kind, (SELECT COALESCE(jsonb_agg(r.found ORDER BY r.place), '[]') FROM ranked r WHERE r.kind = k.kind AND r.place <= 100)) AS results
FROM unnest(ARRAY['workspace', 'project', 'issue', 'cycle', 'module', 'issue_view', 'page', 'intake']) k (kind)
