-- To other work items of the workspace, from `issues` or the one in `related_issue`. What one blocks, or
-- must start or finish after, is kept from the other's side.
INSERT INTO issue_relations (id, issue_id, related_issue_id, relation_type, created_by)
SELECT gen_random_uuid(), CASE WHEN turned.yes THEN x.id ELSE i.id END, CASE WHEN turned.yes THEN i.id ELSE x.id END,
  CASE WHEN turned.yes THEN other_side(new.kind) ELSE new.kind END, :user::uuid
FROM (SELECT :body::jsonb AS body, COALESCE(NULLIF(:body::jsonb ->> 'relation_type', ''), 'relates_to') AS kind) new
CROSS JOIN LATERAL (SELECT new.kind IN ('blocking', 'start_after', 'finish_after') AS yes) turned
JOIN issues i ON i.id = :issue::uuid
JOIN issues x ON x.workspace_id = i.workspace_id AND x.id <> i.id
  AND (CASE WHEN jsonb_typeof(new.body -> 'issues') = 'array' THEN new.body -> 'issues' ELSE jsonb_build_array(new.body -> 'related_issue') END) ? x.id::text
ON CONFLICT DO NOTHING
