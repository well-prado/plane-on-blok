UPDATE pages p SET access = COALESCE((:body::jsonb ->> 'access')::int, 0), updated_at = NOW()
WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid
RETURNING p.id, p.access
