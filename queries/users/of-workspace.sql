SELECT user_answer(u) AS "user"
FROM users u JOIN workspace_members m ON m.user_id = u.id AND m.workspace_id = :workspace::uuid
WHERE u.id::text = lower(:person)
