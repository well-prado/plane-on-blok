SELECT (SELECT jsonb_object_agg(kind, (
    SELECT COALESCE(jsonb_agg(jsonb_build_object('relation_type', r.relation_type, 'id', x.id, 'name', x.name, 'sequence_id', x.sequence_id,
      'project_id', x.project_id, 'priority', x.priority, 'state_id', x.state_id) ORDER BY r.created_at), '[]')
    FROM issue_relations r JOIN issues x ON x.id = r.related_issue_id WHERE r.issue_id = i.id AND r.relation_type = kind))
  FROM unnest(ARRAY['blocking', 'blocked_by', 'duplicate', 'relates_to']) kind) AS relations
FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
