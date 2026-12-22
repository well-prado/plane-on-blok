-- A project's views, or the ones of the whole workspace when no project is given.
SELECT COALESCE(jsonb_agg(row_answer(to_jsonb(v)) ORDER BY v.created_at DESC), '[]') AS views FROM issue_views v
WHERE v.workspace_id = :workspace::uuid AND v.project_id::text IS NOT DISTINCT FROM :project::text
