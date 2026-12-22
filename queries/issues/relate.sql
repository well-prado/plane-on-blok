-- To other work items of the workspace, from `issues` or the one in `related_issue`.
INSERT INTO issue_relations (id, issue_id, related_issue_id, relation_type, created_by)
SELECT gen_random_uuid(), i.id, x.id, COALESCE(NULLIF(new.body ->> 'relation_type', ''), 'relates_to'), :user::uuid
FROM (SELECT :body::jsonb AS body) new
JOIN issues i ON i.id = :issue::uuid
JOIN issues x ON x.workspace_id = i.workspace_id AND x.id <> i.id
  AND (CASE WHEN jsonb_typeof(new.body -> 'issues') = 'array' THEN new.body -> 'issues' ELSE jsonb_build_array(new.body -> 'related_issue') END) ? x.id::text
ON CONFLICT DO NOTHING
