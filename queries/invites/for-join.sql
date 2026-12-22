-- An open invite of a workspace, whether the caller may answer it (it went to their email, or they hold its token),
-- and what they say: an answer that does not say so accepts.
SELECT i.id, lower(i.email) = lower(u.email) OR (:token::text <> '' AND i.token = :token) AS allowed, COALESCE(:accepted::boolean, TRUE) AS accepted
FROM workspace_invites i JOIN workspaces w ON w.id = i.workspace_id JOIN users u ON u.id = :user::uuid
WHERE i.id::text = lower(:invite) AND w.slug = :slug AND NOT i.accepted
