INSERT INTO page_versions (id, page_id, description_html, owned_by)
SELECT gen_random_uuid(), p.id, p.description_html, :user::uuid FROM pages p WHERE p.id = :page::uuid
