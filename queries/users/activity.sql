-- What a person last did, everywhere or in one workspace (`workspace` null for everywhere).
SELECT a.id, a.issue_id, a.project_id, a.workspace_id, a.actor_id, a.verb, a.field, a.old_value, a.new_value, a.old_identifier, a.new_identifier,
  a.comment, plane_time(a.created_at) AS created_at
FROM issue_activities a
WHERE a.actor_id::text = lower(:person) AND (:workspace::text IS NULL OR a.workspace_id::text = :workspace)
ORDER BY a.created_at DESC LIMIT 50
