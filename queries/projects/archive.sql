UPDATE projects p SET archived_at = NOW() WHERE p.id = :project::uuid
RETURNING p.id, plane_time(p.archived_at) AS archived_at
