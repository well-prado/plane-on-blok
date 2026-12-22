-- Only members of the workspace can be a module's members.
INSERT INTO module_members (module_id, user_id)
SELECT :module::uuid, w.user_id FROM workspace_members w
WHERE w.workspace_id = :workspace::uuid AND :body::jsonb -> 'member_ids' ? w.user_id::text
ON CONFLICT DO NOTHING
