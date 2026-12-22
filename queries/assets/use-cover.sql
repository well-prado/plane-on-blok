-- The uploaded covers among `assets` become their project's; the web app sends one.
UPDATE projects p SET cover_image = image_address(a.id), updated_at = NOW()
FROM file_assets a
WHERE :assets::jsonb ? a.id::text AND a.entity_type = 'PROJECT_COVER' AND a.is_uploaded AND NOT a.is_deleted AND p.id = a.project_id AND p.workspace_id = :workspace::uuid
