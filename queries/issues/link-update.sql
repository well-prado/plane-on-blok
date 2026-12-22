UPDATE issue_links l SET title = COALESCE(new.body ->> 'title', l.title), url = COALESCE(web_address(new.body ->> 'url'), l.url),
  metadata = COALESCE(NULLIF(new.body -> 'metadata', 'null'), l.metadata), updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE l.id::text = lower(:link) AND l.issue_id::text = lower(:issue) AND l.project_id = :project::uuid
RETURNING link_answer(l) AS link
