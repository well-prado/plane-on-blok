-- The workspace's work items as one CSV, or the ones of the projects asked for.
SELECT COUNT(*) AS row_count, E'ID,Name,Priority,State,State Group,Created At\n' || COALESCE(string_agg(line, '' ORDER BY identifier, sequence_id), '') AS csv
FROM (
  SELECT p.identifier, i.sequence_id, concat_ws(',', p.identifier || '-' || i.sequence_id, csv_cell(i.name), csv_cell(i.priority),
    csv_cell(s.name), csv_cell(s.state_group), plane_time(i.created_at)) || E'\n' AS line
  FROM issues i JOIN projects p ON p.id = i.project_id JOIN states s ON s.id = i.state_id
  WHERE i.workspace_id = :workspace::uuid AND NOT i.is_draft
    AND (jsonb_array_length(COALESCE(:projects::jsonb, '[]')) = 0 OR :projects::jsonb @> to_jsonb(p.id::text))
) lines
