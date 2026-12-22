UPDATE quick_links q SET updated_at = NOW(), title = CASE WHEN new.body ? 'title' THEN new.body ->> 'title' ELSE q.title END,
  url = CASE WHEN COALESCE(new.body ->> 'url', '') = '' THEN q.url WHEN new.body ->> 'url' ~* '^https?://' THEN new.body ->> 'url' ELSE 'http://' || (new.body ->> 'url') END
FROM (SELECT :body::jsonb AS body) new
WHERE q.id::text = lower(:link) AND q.workspace_id = :workspace::uuid AND q.owner_id = :user::uuid
RETURNING quick_link_answer(q) AS link
