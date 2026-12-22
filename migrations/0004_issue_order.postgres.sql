-- Every issue was created with sort_order 65535, so a card dropped between two on the board took the
-- same value and jumped back on reload. Give each issue of a column a place of its own,
-- in the order the board shows them today.
UPDATE issues SET sort_order = placed.place * 10000
FROM (
  SELECT id, row_number() OVER (PARTITION BY state_id ORDER BY sort_order ASC, sequence_id DESC) AS place
  FROM issues
) AS placed
WHERE placed.id = issues.id;
