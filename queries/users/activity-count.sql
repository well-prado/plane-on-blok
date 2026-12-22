SELECT COUNT(*) AS count FROM issue_activities a WHERE a.actor_id::text = lower(:person) AND a.workspace_id = :workspace::uuid
