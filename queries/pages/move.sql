-- To another project of the workspace, where the old project's labels do not exist.
UPDATE pages p SET project_id = t.id, parent_id = NULL, updated_by = :user::uuid, updated_at = NOW()
FROM projects t WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid AND t.id::text = lower(:target) AND t.workspace_id = p.workspace_id AND t.archived_at IS NULL
RETURNING p.id, p.project_id
