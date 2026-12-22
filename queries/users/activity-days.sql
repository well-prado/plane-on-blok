SELECT to_char(a.created_at, 'YYYY-MM-DD') AS date, COUNT(*) AS count
FROM issue_activities a WHERE a.workspace_id = :workspace::uuid AND a.actor_id = :user::uuid
GROUP BY 1 ORDER BY 1 DESC LIMIT 90
