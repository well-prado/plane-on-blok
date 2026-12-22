-- Whether another state of the project has the name in `body`. A state given no name is called "State".
SELECT EXISTS (
  SELECT 1 FROM states s
  WHERE s.project_id = :project::uuid AND s.id::text <> lower(COALESCE(:state::text, ''))
    AND s.name = CASE WHEN :state::text IS NULL THEN COALESCE(NULLIF(body ->> 'name', ''), 'State') ELSE body ->> 'name' END
) AS taken
FROM (SELECT :body::jsonb AS body) new
