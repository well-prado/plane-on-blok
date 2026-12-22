-- What a person did on one day, as a spreadsheet; a cell that a spreadsheet would run as a formula starts with a quote.
SELECT string_agg(line, E'\r\n' ORDER BY n) || E'\r\n' AS csv, COUNT(*) - 1 AS count
FROM (
  SELECT 0 AS n, 'Actor name,Issue ID,Project,Created at,Action,Field,Old value,New value' AS line
  UNION ALL SELECT * FROM (
    SELECT ROW_NUMBER() OVER (ORDER BY a.created_at DESC, a.id), (
      SELECT string_agg(csv_cell(CASE WHEN cell ~ '^[=+@\t\r-]' THEN '''' || cell ELSE cell END), ',' ORDER BY place)
      FROM unnest(ARRAY[u.display_name, p.identifier || ' - ' || i.sequence_id, p.name, plane_time(a.created_at), a.verb, COALESCE(a.field, ''),
        COALESCE(a.old_value, ''), COALESCE(a.new_value, '')]) WITH ORDINALITY of (cell, place))
    FROM issue_activities a JOIN users u ON u.id = a.actor_id JOIN issues i ON i.id = a.issue_id JOIN projects p ON p.id = a.project_id
    WHERE a.workspace_id = :workspace::uuid AND a.actor_id::text = lower(:person) AND a.project_id IN (SELECT open_projects(:workspace::uuid, :user::uuid))
      AND to_char(a.created_at AT TIME ZONE 'UTC', 'YYYY-MM-DD') = left(:date::text, 10)
      AND COALESCE(a.field, '') NOT IN ('comment', 'vote', 'reaction', 'draft')
    LIMIT 10000
  ) lines
) file
