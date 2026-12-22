SELECT page_detail(p, :user::uuid) || jsonb_build_object('issue_ids', '[]'::jsonb) AS page, p.is_locked
FROM pages p WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid AND can_see(p, :user::uuid)
