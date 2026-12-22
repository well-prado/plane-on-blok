-- A workspace's work items, or one project's, by how far they are and how urgent.
WITH shown AS (
  SELECT s.state_group, i.priority FROM issues i JOIN states s ON s.id = i.state_id
  WHERE i.workspace_id = :workspace::uuid AND (:project::text IS NULL OR i.project_id::text = :project) AND i.archived_at IS NULL AND NOT i.is_draft
)
SELECT (SELECT COUNT(*) FROM shown) AS total,
  (SELECT COUNT(*) FROM shown WHERE state_group = 'completed') AS completed,
  (SELECT jsonb_agg(jsonb_build_object('name', g.name, 'count', (SELECT COUNT(*) FROM shown WHERE state_group = g.name)) ORDER BY g.place)
   FROM unnest(ARRAY['backlog', 'unstarted', 'started', 'completed', 'cancelled', 'triage']) WITH ORDINALITY g (name, place)) AS state_group,
  (SELECT jsonb_agg(jsonb_build_object('name', g.name, 'count', (SELECT COUNT(*) FROM shown WHERE priority = g.name)) ORDER BY g.place)
   FROM unnest(ARRAY['urgent', 'high', 'medium', 'low', 'none']) WITH ORDINALITY g (name, place)) AS priority
