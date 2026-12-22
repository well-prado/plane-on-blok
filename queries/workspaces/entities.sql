-- What can be mentioned or linked to, for each kind in `query_type`.
SELECT COALESCE(jsonb_object_agg(k.kind, found_entities(k.kind, :workspace::uuid, :user::uuid, :role::int, :project::uuid, q ->> 'query',
  LEAST(100, COALESCE(substring(q ->> 'count' FROM '^\d{1,3}$')::int, 5)))), '{}') AS results
FROM (SELECT :query::jsonb AS q) asked, LATERAL (SELECT DISTINCT btrim(x) AS kind FROM regexp_split_to_table(COALESCE(NULLIF(q ->> 'query_type', ''), 'user_mention'), ',') x) k
