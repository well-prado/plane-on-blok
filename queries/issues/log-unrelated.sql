-- A line for each of the two, read before their relation goes.
INSERT INTO issue_activities (id, issue_id, project_id, workspace_id, actor_id, verb, field, old_value, new_value, old_identifier, comment, created_at)
SELECT gen_random_uuid(), i.id, i.project_id, i.workspace_id, :user::uuid, 'deleted', side.kind, issue_key(side.other), '', side.other, 'deleted ' || side.kind || ' relation', clock_timestamp()
FROM issue_relations r, LATERAL (VALUES (r.issue_id, r.related_issue_id, r.relation_type), (r.related_issue_id, r.issue_id, other_side(r.relation_type))) side (issue, other, kind)
JOIN issues i ON i.id = side.issue
WHERE (r.issue_id::text = lower(:issue) AND r.related_issue_id::text = lower(:related) AND COALESCE(:relation::text, r.relation_type) = r.relation_type)
  OR (r.related_issue_id::text = lower(:issue) AND r.issue_id::text = lower(:related) AND COALESCE(:relation::text, other_side(r.relation_type)) = other_side(r.relation_type))
