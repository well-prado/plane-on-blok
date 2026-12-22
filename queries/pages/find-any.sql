SELECT p.id AS page_id, NOT p.is_locked AS can_edit, p.access
FROM pages p WHERE p.id::text = lower(:page) AND p.workspace_id = :workspace::uuid
