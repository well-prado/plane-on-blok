-- Always one row: why these points cannot be saved in an estimate of this type (the asked one, else the one it has), or null.
SELECT CASE
  WHEN :body::jsonb ? 'estimate_points' AND asked.total = 0 THEN 'Estimate points are required'
  WHEN asked.longest > 20 THEN 'Value can''t be more than 20 characters'
  WHEN asked.words > 0 AND asked.type = 'points' THEN 'Value must be a number for a points estimate'
END AS problem
FROM (
  SELECT COUNT(v.value) AS total, MAX(length(v.value)) AS longest, COUNT(*) FILTER (WHERE NOT is_points(v.value)) AS words,
    COALESCE(MAX(:body::jsonb #>> '{estimate,type}'), MAX(:body::jsonb ->> 'type'), (SELECT e.type FROM estimates e WHERE e.id::text = lower(:estimate::text))) AS type
  FROM (SELECT) one LEFT JOIN (
    SELECT COALESCE(p ->> 'value', '') FROM jsonb_array_elements(CASE jsonb_typeof(:body::jsonb -> 'estimate_points') WHEN 'array' THEN :body::jsonb -> 'estimate_points' ELSE '[]' END) p
    UNION ALL SELECT :body::jsonb ->> 'value' WHERE :body::jsonb ->> 'value' IS NOT NULL
  ) v (value) ON TRUE
) asked
