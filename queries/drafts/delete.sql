DELETE FROM issues WHERE id::text = lower(:draft) AND workspace_id = :workspace::uuid AND is_draft AND (created_by = :user::uuid OR :role::int = 20)
