-- The work items the web app must forget: the archived ones, newest first.
SELECT COALESCE(jsonb_agg(i.id ORDER BY i.archived_at DESC), '[]') AS ids FROM issues i WHERE i.project_id = :project::uuid AND i.archived_at IS NOT NULL
