UPDATE projects p SET archived_at = NOW() WHERE p.id = :project::uuid
RETURNING p.id, to_char(p.archived_at, 'YYYY-MM-DD') AS archived_at
