INSERT INTO exporter_history AS e (id, workspace_id, project_ids, provider, status, csv_content, initiated_by)
VALUES (gen_random_uuid(), :workspace::uuid, COALESCE(:projects::jsonb, '[]'), 'csv', 'completed', :csv, :user::uuid)
RETURNING e.id, e.workspace_id, e.project_ids, e.provider, e.status, plane_time(e.created_at) AS created_at
