-- The lists of ids a request names, whichever way it names them.
SELECT COALESCE(NULLIF(body -> 'issues', 'null'), CASE WHEN body ->> 'issue_id' IS NOT NULL THEN jsonb_build_array(body -> 'issue_id') END, '[]') AS issues,
  COALESCE(NULLIF(body -> 'modules', 'null'), '[]') AS modules, COALESCE(NULLIF(body -> 'removed_modules', 'null'), '[]') AS removed
FROM (SELECT :body::jsonb AS body) new
