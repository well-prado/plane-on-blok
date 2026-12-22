-- How long a new token lasts: until the date asked for, a year at most; 90 days when none was.
-- BLOK refuses a JWT without an expiry, so every token has one. `refused`: the date is past, or no date.
SELECT gen_random_uuid() AS id, moment AS now, LEAST(lasts, 365 * 86400)::int AS lasts, lasts <= 0 AS refused
FROM (
  SELECT moment, CASE
    WHEN asked IS NULL THEN 90 * 86400
    WHEN NOT pg_input_is_valid(asked, 'timestamptz') THEN 0
    ELSE floor(extract(epoch FROM asked::timestamptz)) - moment END AS lasts
  FROM (SELECT floor(extract(epoch FROM NOW()))::bigint AS moment, NULLIF(btrim(:asked::text), '') AS asked) request
) plan
