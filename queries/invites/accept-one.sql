UPDATE workspace_invites SET accepted = TRUE WHERE id = :invite::uuid AND NOT accepted
