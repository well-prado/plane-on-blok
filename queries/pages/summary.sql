SELECT p.id, p.name, p.color, p.access, p.is_locked, plane_time(p.archived_at) AS archived_at,
  plane_time(p.created_at) AS created_at, plane_time(p.updated_at) AS updated_at
FROM pages p WHERE p.project_id = :project::uuid
ORDER BY p.updated_at DESC
