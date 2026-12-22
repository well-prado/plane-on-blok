-- What is wrong with the dates of a new cycle, or null: it has both, in order, or none.
SELECT CASE
  WHEN (starts IS NULL) <> (ends IS NULL) THEN 'Both start date and end date are either required or are to be null'
  WHEN starts > ends THEN 'Start date cannot exceed end date'
END AS problem
FROM (SELECT plane_day(:body::jsonb ->> 'start_date') AS starts, plane_day(:body::jsonb ->> 'end_date') AS ends) asked
