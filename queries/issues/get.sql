SELECT issue_detail(i, :user::uuid, COALESCE(:expand::text, '')) AS issue FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
