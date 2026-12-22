SELECT COALESCE(jsonb_agg(page_version_answer(v) ORDER BY v.created_at DESC), '[]') AS versions
FROM (SELECT v.* FROM page_versions v JOIN pages p ON p.id = v.page_id WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid AND can_see(p, :user::uuid) ORDER BY v.created_at DESC LIMIT 30) v
