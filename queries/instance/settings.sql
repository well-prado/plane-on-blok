-- Every setting of the instance: the ones God Mode knows, with their default until saved, then any other saved.
SELECT COALESCE(c.key, known.key) AS key, COALESCE(c.value, known.value) AS value,
  COALESCE(c.key, known.key) ~ '(SECRET|PASSWORD)$' AND COALESCE(c.key, known.key) !~ '^ENABLE_' AS is_encrypted
FROM (VALUES
  (1, 'ENABLE_SIGNUP', '0'), -- closed until an admin opens it: only the first account and invited emails sign up
  (2, 'ENABLE_EMAIL_PASSWORD', '1'), (3, 'ENABLE_MAGIC_LINK_LOGIN', '0'), (4, 'DISABLE_WORKSPACE_CREATION', '0'),
  (5, 'GOOGLE_CLIENT_ID', ''), (6, 'GITHUB_CLIENT_ID', ''), (7, 'GITLAB_CLIENT_ID', ''), (8, 'EMAIL_HOST', ''), (9, 'EMAIL_PORT', '587')
) known (place, key, value) FULL JOIN instance_configurations c ON c.key = known.key
ORDER BY known.place NULLS LAST, 1
