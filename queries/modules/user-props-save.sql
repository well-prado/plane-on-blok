INSERT INTO module_user_properties AS u (module_id, user_id, props)
SELECT m.id, :user::uuid, edited_props(:body::jsonb) FROM modules m WHERE m.id::text = lower(:module) AND m.project_id = :project::uuid
ON CONFLICT (module_id, user_id) DO UPDATE SET props = u.props || EXCLUDED.props, updated_at = NOW()
