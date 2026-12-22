SELECT workspace_answer(w, :role::int) AS workspace FROM workspaces w WHERE w.id = :workspace::uuid
