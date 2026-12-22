DELETE FROM issue_relations r USING issues i
WHERE i.id = r.issue_id AND i.id::text = lower(:issue) AND i.project_id = :project::uuid AND r.related_issue_id::text = lower(:related)
