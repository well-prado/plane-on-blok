-- No row when the page is locked and the edit does not unlock it.
UPDATE pages p SET name = COALESCE(new.body ->> 'name', p.name), description_html = COALESCE(new.body ->> 'description_html', p.description_html),
  is_locked = COALESCE((new.body ->> 'is_locked')::boolean, p.is_locked), updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid AND (NOT p.is_locked OR new.body ->> 'is_locked' = 'false')
RETURNING page_answer(p) AS page
