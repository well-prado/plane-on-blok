-- The caller's role in each live project of a workspace they are in, by project id.
SELECT COALESCE(jsonb_object_agg(p.id, COALESCE(m.role, :role::int)), '{}') AS roles
FROM projects p LEFT JOIN project_members m ON m.project_id = p.id AND m.user_id = :user::uuid
WHERE p.workspace_id = :workspace::uuid AND p.archived_at IS NULL
