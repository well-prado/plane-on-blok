-- What of a workspace has the text in its name, or is the work item it names (CORE-12).
WITH asked AS (
  SELECT lower(btrim(COALESCE(NULLIF(:search::text, ''), :q::text, ''))) AS text
), hit AS (
  SELECT 'issue' AS kind, i.updated_at AS at, 25 AS most, jsonb_build_object(
    'id', i.id, 'name', i.name, 'sequence_id', i.sequence_id, 'project_id', i.project_id, 'project__identifier', p.identifier,
    'workspace_id', i.workspace_id, 'workspace__slug', :slug::text, 'priority', i.priority, 'state_id', i.state_id) AS found
  FROM asked, issues i JOIN projects p ON p.id = i.project_id
  WHERE i.workspace_id = :workspace::uuid AND i.archived_at IS NULL AND NOT i.is_draft
    AND (strpos(lower(i.name), asked.text) > 0 OR strpos(lower(p.identifier || '-' || i.sequence_id), asked.text) > 0)
  UNION ALL
  SELECT 'project', p.updated_at, 10, jsonb_build_object('id', p.id, 'name', p.name, 'identifier', p.identifier)
  FROM asked, projects p
  WHERE p.workspace_id = :workspace::uuid AND (strpos(lower(p.name), asked.text) > 0 OR strpos(lower(p.identifier), asked.text) > 0)
  UNION ALL
  SELECT t.kind, t.updated_at, 10, jsonb_build_object('id', t.id, 'name', t.name, 'project_id', t.project_id)
  FROM asked, (
    SELECT 'cycle' AS kind, id, name, project_id, workspace_id, updated_at FROM cycles
    UNION ALL SELECT 'module', id, name, project_id, workspace_id, updated_at FROM modules
    UNION ALL SELECT 'page', id, name, project_id, workspace_id, updated_at FROM pages
    UNION ALL SELECT 'issue_view', id, name, project_id, workspace_id, updated_at FROM issue_views
  ) t
  WHERE t.workspace_id = :workspace::uuid AND strpos(lower(t.name), asked.text) > 0
), ranked AS (
  SELECT hit.*, ROW_NUMBER() OVER (PARTITION BY kind ORDER BY at DESC) AS place FROM hit
)
SELECT jsonb_build_object('workspace', '[]'::jsonb) || (
  SELECT jsonb_object_agg(k.kind, (
    SELECT COALESCE(jsonb_agg(r.found ORDER BY r.place), '[]') FROM ranked r WHERE r.kind = k.kind AND r.place <= r.most))
  FROM unnest(ARRAY['issue', 'project', 'cycle', 'module', 'page', 'issue_view']) k (kind)
) AS results
