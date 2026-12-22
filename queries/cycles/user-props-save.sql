INSERT INTO cycle_user_properties AS u (cycle_id, user_id, props)
SELECT c.id, :user::uuid, edited_props(:body::jsonb) FROM cycles c WHERE c.id::text = lower(:cycle) AND c.project_id = :project::uuid
ON CONFLICT (cycle_id, user_id) DO UPDATE SET props = u.props || EXCLUDED.props, updated_at = NOW()
