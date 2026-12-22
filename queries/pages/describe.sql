UPDATE pages p SET description_html = COALESCE(NULLIF(:html::text, ''), '<p></p>'), updated_at = NOW()
WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid
RETURNING p.id, page_answer(p) AS page
