-- `edit` names what changes: read and archived are true or false, and snoozed_till a time, or null to wake it.
UPDATE notifications n SET updated_at = NOW(),
  read_at = CASE edit ->> 'read' WHEN 'true' THEN COALESCE(n.read_at, NOW()) WHEN 'false' THEN NULL ELSE n.read_at END,
  archived_at = CASE edit ->> 'archived' WHEN 'true' THEN COALESCE(n.archived_at, NOW()) WHEN 'false' THEN NULL ELSE n.archived_at END,
  snoozed_till = CASE WHEN edit ? 'snoozed_till' THEN (edit ->> 'snoozed_till')::timestamptz ELSE n.snoozed_till END
FROM (SELECT :edit::jsonb AS edit) new
WHERE n.id::text = lower(:notification) AND n.workspace_id = :workspace::uuid AND n.receiver_id = :user::uuid
RETURNING notification_answer(n) AS notification
