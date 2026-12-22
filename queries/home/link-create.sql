-- An address without its scheme is one of the web's, as people type it. The same address twice is a conflict.
INSERT INTO quick_links AS q (id, workspace_id, owner_id, url, title, metadata)
SELECT gen_random_uuid(), :workspace::uuid, :user::uuid,
  CASE WHEN body ->> 'url' ~* '^https?://' THEN body ->> 'url' ELSE 'http://' || (body ->> 'url') END, body ->> 'title',
  CASE WHEN jsonb_typeof(body -> 'metadata') = 'object' THEN body -> 'metadata' ELSE '{}' END
FROM (SELECT :body::jsonb AS body) new
RETURNING quick_link_answer(q) AS link
