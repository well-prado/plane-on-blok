-- Always one row: the address as it is kept (http:// is added when it has no scheme) and what is wrong with it, or null.
SELECT asked.url, CASE
  WHEN asked.url IS NULL AND :link::text IS NOT NULL THEN NULL
  WHEN asked.url IS NULL OR asked.url !~* '^https?://[^\s/?#]+\S*$' THEN 'Invalid URL format.'
  WHEN EXISTS (SELECT 1 FROM module_links l WHERE l.module_id::text = lower(:module) AND l.url = asked.url AND l.id::text IS DISTINCT FROM lower(:link::text)) THEN 'URL already exists.'
END AS problem
FROM (SELECT CASE WHEN body ->> 'url' ~* '^https?://' THEN body ->> 'url' ELSE 'http://' || NULLIF(body ->> 'url', '') END AS url FROM (SELECT :body::jsonb AS body) new) asked
