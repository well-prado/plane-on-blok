DELETE FROM issue_views v WHERE v.id::text = lower(:view) AND v.workspace_id = :workspace::uuid AND v.project_id::text IS NOT DISTINCT FROM :project::text
