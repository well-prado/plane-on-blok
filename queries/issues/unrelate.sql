-- Whichever side it was kept from; `relation` null takes away every relation between the two.
DELETE FROM issue_relations r USING issues i
WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid AND (
  (r.issue_id = i.id AND r.related_issue_id::text = lower(:related) AND COALESCE(:relation::text, r.relation_type) = r.relation_type)
  OR (r.related_issue_id = i.id AND r.issue_id::text = lower(:related) AND COALESCE(:relation::text, other_side(r.relation_type)) = other_side(r.relation_type)))
