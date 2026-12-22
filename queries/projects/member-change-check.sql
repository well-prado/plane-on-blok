-- A project's member, by the membership's id or the person's, and why the caller may not give them `role`, or
-- remove them when it is null. An admin of the workspace may do it to anyone of the project, but themself.
SELECT m.user_id AS person, CASE
  WHEN m.user_id = :user::uuid AND :role::int IS NULL THEN 'You cannot remove yourself from the project: leave it instead.'
  WHEN m.user_id = :user::uuid AND NOT me.boss THEN 'You cannot update your own role.'
  WHEN m.role > me.role AND NOT me.boss THEN 'You cannot change someone with a higher role than yours.'
  WHEN w.role <= 5 AND :role::int > 5 THEN 'A guest of the workspace can only be a guest of its projects.'
  END AS refused
FROM project_members m LEFT JOIN workspace_members w ON w.workspace_id = m.workspace_id AND w.user_id = m.user_id, (
  SELECT x.role >= 20 AS boss, COALESCE(p.role, x.role) AS role
  FROM workspace_members x LEFT JOIN project_members p ON p.project_id = :project::uuid AND p.user_id = x.user_id
  WHERE x.workspace_id = :workspace::uuid AND x.user_id = :user::uuid
) me
WHERE m.project_id = :project::uuid AND lower(:member) IN (m.id::text, m.user_id::text)
