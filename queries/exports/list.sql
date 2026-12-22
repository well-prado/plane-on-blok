SELECT COALESCE(jsonb_agg(row_answer(to_jsonb(last)) ORDER BY last.created_at DESC), '[]') AS exports, COUNT(*) AS total
FROM (
  SELECT e.id, e.workspace_id, e.project_ids, e.provider, e.status, e.initiated_by, e.created_at
  FROM exporter_history e WHERE e.workspace_id = :workspace::uuid ORDER BY e.created_at DESC LIMIT 20
) last
