UPDATE workspaces w SET logo_url = image_address(a.id), updated_at = NOW()
FROM file_assets a WHERE a.id = :asset::uuid AND w.id = a.workspace_id
