-- The Yjs document of a page, empty when nobody has edited it live yet. A private page is its owner's alone.
SELECT COALESCE(translate(encode(l.state, 'base64'), E'\n', ''), '') AS document
FROM pages p LEFT JOIN page_live l ON l.page_id = p.id
WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid AND (p.access = 0 OR p.owned_by::text = :user)
