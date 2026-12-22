DELETE FROM page_labels x USING labels l, pages p
WHERE l.id = x.label_id AND p.id = x.page_id AND p.id = :page::uuid AND l.project_id IS NOT NULL AND l.project_id <> p.project_id
