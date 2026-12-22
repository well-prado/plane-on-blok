-- An avatar, a cover or a logo: shown beside a name wherever it appears, so for whoever is signed in.
SELECT a.id FROM file_assets a
WHERE a.id::text = lower(:asset) AND NOT a.is_deleted AND a.entity_type IN ('USER_AVATAR', 'USER_COVER', 'WORKSPACE_LOGO', 'PROJECT_COVER')
