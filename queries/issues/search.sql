SELECT i.id, i.name, i.sequence_id, i.priority, i.state_id
FROM issues i
WHERE i.project_id = :project::uuid AND i.archived_at IS NULL AND NOT i.is_draft
  AND strpos(lower(i.name), lower(btrim(COALESCE(NULLIF(:search::text, ''), :q::text, '')))) > 0
ORDER BY i.updated_at DESC LIMIT 50
