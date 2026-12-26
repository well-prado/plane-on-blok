-- What the sign-in screen needs, and no more: an anonymous caller never gets the user count, the
-- email whitelist, versions or integration ids. A signed-in one gets the full object.
SELECT public.config || CASE WHEN :user::text IS NULL THEN '{}' ELSE '{
    "github_app_name": "", "slack_client_id": null, "has_unsplash_configured": false, "has_llm_configured": false,
    "file_size_limit": 5242880, "instance_changelog_url": "https://sites.plane.so/pages/691ef037bcfe416a902e48cb55f59891/"
  }'::jsonb END AS config,
  public.instance || CASE WHEN :user::text IS NULL THEN '{}' ELSE '{
    "id": "00000000-0000-4000-8000-000000000001", "instance_id": "blok3-plane-001", "edition": "PLANE_COMMUNITY",
    "current_version": "1.5.1-blok3", "latest_version": "v1.5.1", "domain": "", "namespace": null, "whitelist_emails": null,
    "is_telemetry_enabled": false, "is_support_required": false, "is_verified": true, "deleted_at": null
  }'::jsonb || jsonb_build_object('user_count', public.users, 'created_at', plane_time(NOW()), 'updated_at', plane_time(NOW()),
    'last_checked_at', plane_time(NOW())) END AS instance
FROM (
  SELECT known.users, jsonb_build_object(
      -- The same rule as the sign-up: the first account, or everyone when an admin opened it.
      'enable_signup', known.users = 0 OR known.open = '1',
      'is_email_password_enabled', TRUE, 'is_smtp_configured', :mail::boolean, 'is_self_managed', TRUE
    ) || '{
      "is_workspace_creation_disabled": false, "is_google_enabled": false, "is_github_enabled": false, "is_gitlab_enabled": false,
      "is_gitea_enabled": false, "is_magic_login_enabled": false,
      "admin_base_url": null, "space_base_url": null, "app_base_url": null
    }'::jsonb AS config,
    jsonb_build_object('instance_name', COALESCE(NULLIF(known.name, ''), 'Plane on BLOK 3 Rust Core'),
      'is_setup_done', TRUE, 'is_signup_screen_visited', TRUE) AS instance
  FROM (SELECT (SELECT COUNT(*) FROM users) AS users,
      COALESCE((SELECT value FROM instance_configurations WHERE key = 'ENABLE_SIGNUP'), '0') AS open,
      (SELECT value FROM instance_configurations WHERE key = 'INSTANCE_NAME') AS name) known
) public
