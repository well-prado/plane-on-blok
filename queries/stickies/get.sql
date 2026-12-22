SELECT sticky_answer(s) AS sticky FROM stickies s
WHERE s.id::text = lower(:sticky) AND s.workspace_id = :workspace::uuid AND s.owner_id = :user::uuid
