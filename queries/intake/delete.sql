-- With its work item, unless it was accepted: then only the item goes.
DELETE FROM issues i USING intake_issues n WHERE n.id = :item::uuid AND i.id = n.issue_id AND n.status <> 1
