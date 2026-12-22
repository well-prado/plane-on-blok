SELECT CASE WHEN m.role >= 20 AND NOT EXISTS (SELECT 1 FROM project_members o WHERE o.project_id = m.project_id AND o.user_id <> m.user_id AND o.role >= 20)
  THEN 'You are the only admin of this project: make someone else an admin, or delete the project.' END AS refused
FROM project_members m WHERE m.project_id = :project::uuid AND m.user_id = :user::uuid
