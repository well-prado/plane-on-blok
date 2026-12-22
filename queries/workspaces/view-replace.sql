-- The whole view at once, as the "my work" page saves it.
UPDATE workspace_members m SET view_props = merge_view_props(m.view_props, COALESCE(NULLIF(:view::jsonb, 'null'), '{}')), updated_at = NOW()
WHERE m.workspace_id = :workspace::uuid AND m.user_id = :user::uuid
