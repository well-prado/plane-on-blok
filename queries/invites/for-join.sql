-- An open invite of a workspace, and whether the caller may take it: it went to their email, or they hold its token.
SELECT i.id, lower(i.email) = lower(u.email) OR (:token::text <> '' AND i.token = :token) AS allowed
FROM workspace_invites i JOIN workspaces w ON w.id = i.workspace_id JOIN users u ON u.id = :user::uuid
WHERE i.id::text = lower(:invite) AND w.slug = :slug AND NOT i.accepted
