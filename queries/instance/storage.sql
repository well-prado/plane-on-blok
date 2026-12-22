-- What fills the database: its largest tables, BLOK's own included.
SELECT c.relname AS "table", pg_total_relation_size(c.oid) AS bytes, GREATEST(c.reltuples, 0)::bigint AS rows_estimate
FROM pg_class c WHERE c.relkind = 'r' AND c.relnamespace = 'public'::regnamespace
ORDER BY 2 DESC LIMIT 20
