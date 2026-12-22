SELECT (SELECT jsonb_object_agg(k.kind, (SELECT COALESCE(jsonb_agg(r.answer ORDER BY r.at), '[]') FROM related_issues(i.id) r WHERE r.kind = k.kind))
  FROM unnest(ARRAY['blocking', 'blocked_by', 'duplicate', 'relates_to', 'start_after', 'start_before', 'finish_after', 'finish_before']) k (kind)) AS relations
FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
