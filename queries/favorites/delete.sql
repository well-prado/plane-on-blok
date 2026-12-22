-- A folder goes with what is in it.
DELETE FROM user_favorites WHERE workspace_id = :workspace::uuid AND user_id = :user::uuid AND lower(:favorite) IN (id::text, parent_id::text)
