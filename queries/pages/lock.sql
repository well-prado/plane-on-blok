UPDATE pages p SET is_locked = :locked::boolean, updated_at = NOW()
WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid
RETURNING page_answer(p) AS page
