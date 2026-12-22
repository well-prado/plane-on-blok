-- An open invite, for the page its link leads to: whoever has the link sees it, never the token that accepts it.
SELECT invite_answer(i) - 'token' - 'invite_link' AS invite
FROM workspace_invites i JOIN workspaces w ON w.id = i.workspace_id WHERE i.id::text = lower(:invite) AND w.slug = :slug AND NOT i.accepted
