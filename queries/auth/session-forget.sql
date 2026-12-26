-- One session that was closed. One opened before user_sessions existed has no id, and no row.
DELETE FROM user_sessions WHERE id::text = :id
