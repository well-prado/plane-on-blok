-- What the routes that left plane/features@1, plane/spaces@1 and plane/exporter@1 share.

-- A row as Plane's clients read it: every time in it as plane_time() writes one.
CREATE FUNCTION row_answer(r JSONB) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT COALESCE(jsonb_object_agg(key, CASE
    WHEN key ~ '(_at|_till|_time)$' AND jsonb_typeof(value) = 'string' THEN to_jsonb(plane_time((value #>> '{}')::timestamptz))
    ELSE value END), '{}')
  FROM jsonb_each(r)
$$;

-- An intake item with the work item it brought.
CREATE FUNCTION intake_answer(n intake_issues) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT row_answer(to_jsonb(n)) || jsonb_build_object('issue', issue.answer, 'issue_detail', issue.answer)
  FROM (SELECT jsonb_build_object('id', i.id, 'name', i.name, 'sequence_id', i.sequence_id, 'priority', i.priority, 'state_id', i.state_id,
      'description_html', i.description_html, 'project_id', i.project_id, 'workspace_id', i.workspace_id) AS answer
    FROM issues i WHERE i.id = n.issue_id) issue
$$;

-- The layouts a published board offers: only the ones Plane knows, as booleans; null when none was sent.
CREATE FUNCTION board_layouts(props JSONB) RETURNS JSONB LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN jsonb_typeof(props) = 'object' THEN
    (SELECT COALESCE(jsonb_object_agg(l, COALESCE(props ->> l, '') = 'true'), '{}')
     FROM unnest(ARRAY['list', 'kanban', 'calendar', 'gantt', 'spreadsheet']) l WHERE props -> l IS NOT NULL) END
$$;

-- One value of a CSV line, quoted when it has to be.
CREATE FUNCTION csv_cell(v TEXT) RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN v ~ '[",\n\r]' THEN '"' || replace(v, '"', '""') || '"' ELSE COALESCE(v, '') END
$$;
