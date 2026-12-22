SELECT COALESCE(jsonb_agg(row_answer(to_jsonb(last)) ORDER BY last.created_at DESC), '[]') AS notifications
FROM (
  SELECT * FROM notifications n
  WHERE n.workspace_id = :workspace::uuid AND n.receiver_id = :user::uuid AND n.archived_at IS NULL
  ORDER BY n.created_at DESC LIMIT 50
) last
