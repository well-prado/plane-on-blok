-- The members of each project the caller is in, by the project's id.
SELECT COALESCE(jsonb_object_agg(of.project_id, of.members), '{}') AS members
FROM (
  SELECT m.project_id, jsonb_agg(project_member_answer(m) ORDER BY m.role DESC, m.created_at) AS members
  FROM project_members m JOIN project_members mine ON mine.project_id = m.project_id AND mine.user_id = :user::uuid
  WHERE m.workspace_id = :workspace::uuid GROUP BY m.project_id
) of
