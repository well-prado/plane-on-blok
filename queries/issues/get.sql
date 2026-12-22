SELECT issue_card(i) AS issue FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
