-- How long a new token lasts: until the date asked for, a year at most, which is the longest BLOK signs;
-- that whole year when `expired_at` is null, as the web app's "Never expires" sends it; 90 days when
-- the request does not name one. The row keeps the date it really ends. `refused`: past, or no date.
SELECT gen_random_uuid() AS id, moment AS now, LEAST(lasts, 365 * 86400)::int AS lasts, lasts <= 0 AS refused
FROM (
  SELECT moment, CASE
    WHEN endless THEN 365 * 86400
    WHEN asked IS NULL THEN 90 * 86400
    WHEN NOT pg_input_is_valid(asked, 'timestamptz') THEN 0
    ELSE floor(extract(epoch FROM asked::timestamptz)) - moment END AS lasts
  FROM (SELECT floor(extract(epoch FROM NOW()))::bigint AS moment, NULLIF(btrim(r.body ->> 'expired_at'), '') AS asked,
      COALESCE(r.body -> 'expired_at' = 'null', FALSE) AS endless
    FROM (SELECT :request::jsonb AS body) r) request
) plan
