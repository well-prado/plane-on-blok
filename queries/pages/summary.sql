SELECT COUNT(*) FILTER (WHERE p.archived_at IS NULL AND p.access = 0) AS public_pages, COUNT(*) FILTER (WHERE p.archived_at IS NULL AND p.access = 1) AS private_pages,
  COUNT(*) FILTER (WHERE p.archived_at IS NOT NULL) AS archived_pages
FROM pages p WHERE p.project_id = :project::uuid AND can_see(p, :user::uuid) AND (:role::int > 5 OR p.owned_by = :user::uuid)
