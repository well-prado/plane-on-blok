-- Takes what is due: one line for each person and work item, with their notifications.
WITH due AS (
  DELETE FROM notice_mails m WHERE m.notification_id IN (SELECT w.notification_id FROM notice_mails w WHERE w.due_at <= NOW() ORDER BY w.due_at LIMIT 500 FOR UPDATE SKIP LOCKED)
  RETURNING m.notification_id
)
SELECT min(n.id::text) AS id, jsonb_agg(n.id) AS notifications FROM due JOIN notifications n ON n.id = due.notification_id GROUP BY n.receiver_id, n.entity_identifier
