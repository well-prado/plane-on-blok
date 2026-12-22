-- The member an admin is giving another role to, by the membership's id or the person's, and why they may not.
SELECT m.user_id AS person, CASE
  WHEN m.user_id = :user::uuid THEN 'You cannot update your own role.'
  WHEN :role::int = 5 AND only_project_admin(m.workspace_id, m.user_id)
    THEN 'This person is the only admin of some projects: make someone else an admin there first.' END AS refused
FROM workspace_members m WHERE m.workspace_id = :workspace::uuid AND lower(:member) IN (m.id::text, m.user_id::text)
