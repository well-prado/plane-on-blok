SELECT to_jsonb(n) || jsonb_build_object('read_at', plane_time(n.read_at), 'snoozed_till', plane_time(n.snoozed_till),
  'archived_at', plane_time(n.archived_at), 'created_at', plane_time(n.created_at)) AS notification
FROM notifications n
WHERE n.id::text = lower(:notification) AND n.workspace_id = :workspace::uuid AND n.receiver_id = :user::uuid
