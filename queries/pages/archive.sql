UPDATE pages p SET archived_at = NOW(), updated_at = NOW()
WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid
RETURNING p.id, plane_time(p.archived_at) AS archived_at
