SELECT name AS value, name AS label, to_char(utc_offset, 'HH24:MI') AS utc_offset
FROM pg_timezone_names
WHERE name = 'UTC' OR name ~ '^(Africa|America|Antarctica|Asia|Atlantic|Australia|Europe|Indian|Pacific)/'
ORDER BY name <> 'UTC', name
