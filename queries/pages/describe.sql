-- No row when the page is locked, archived or somebody else's private page.
UPDATE pages p SET description_html = COALESCE(NULLIF(:html::text, ''), '<p></p>'), updated_at = NOW()
WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid AND (p.access = 0 OR p.owned_by::text = :user)
  AND NOT p.is_locked AND p.archived_at IS NULL
RETURNING p.id, page_answer(p) AS page
