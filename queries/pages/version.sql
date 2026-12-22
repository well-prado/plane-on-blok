SELECT page_version_answer(v) AS version
FROM page_versions v JOIN pages p ON p.id = v.page_id
WHERE v.id::text = lower(:version) AND p.id::text = lower(:page) AND p.project_id = :project::uuid AND can_see(p, :user::uuid)
