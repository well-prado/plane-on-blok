-- Whether each person of `members` ([{member_id, role}]) is in the workspace with a role that allows the one asked.
SELECT CASE
  WHEN COUNT(*) = 0 THEN 'At least one member is required.'
  WHEN BOOL_OR(w.id IS NULL) THEN 'Only members of the workspace can join its projects.'
  WHEN BOOL_OR(COALESCE((a.item ->> 'role')::int, 5) NOT IN (5, 15, 20)) THEN 'A role is 5 (guest), 15 (member) or 20 (admin).'
  WHEN BOOL_OR(w.role >= 20 AND COALESCE((a.item ->> 'role')::int, 5) < 20) THEN 'An admin of the workspace is an admin of its projects.'
  WHEN BOOL_OR(w.role <= 5 AND COALESCE((a.item ->> 'role')::int, 5) > 5) THEN 'A guest of the workspace can only be a guest of its projects.'
  END AS refused
FROM jsonb_array_elements(:members::jsonb) a (item)
LEFT JOIN workspace_members w ON w.workspace_id = :workspace::uuid AND w.user_id::text = lower(a.item ->> 'member_id')
