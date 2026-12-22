-- A page as Plane's web app reads it.
CREATE FUNCTION page_answer(p pages) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT to_jsonb(p) || jsonb_build_object(
    'project_ids', jsonb_build_array(p.project_id), 'workspace', p.workspace_id,
    'archived_at', plane_time(p.archived_at), 'created_at', plane_time(p.created_at), 'updated_at', plane_time(p.updated_at)
  )
$$;
