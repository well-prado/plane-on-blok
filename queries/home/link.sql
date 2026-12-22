SELECT quick_link_answer(q) AS link FROM quick_links q
WHERE q.id::text = lower(:link) AND q.workspace_id = :workspace::uuid AND q.owner_id = :user::uuid
