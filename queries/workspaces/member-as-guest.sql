-- A guest of the workspace is a guest of each of its projects.
UPDATE project_members SET role = 5, updated_at = NOW()
WHERE workspace_id = :workspace::uuid AND user_id = :person::uuid AND role > 5
