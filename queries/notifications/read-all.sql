-- Marks as read what the inbox shows: `body` may ask for the snoozed or the archived ones, or for one type.
UPDATE notifications n SET read_at = NOW(), updated_at = NOW()
FROM (SELECT COALESCE(NULLIF(:body::jsonb, 'null'), '{}') AS body) asked
WHERE n.workspace_id = :workspace::uuid AND n.receiver_id = :user::uuid AND n.read_at IS NULL
  AND CASE WHEN asked.body ->> 'snoozed' = 'true' THEN n.snoozed_till IS NOT NULL ELSE n.snoozed_till IS NULL OR n.snoozed_till <= NOW() END
  AND (COALESCE(asked.body ->> 'archived', 'false') = 'true') = (n.archived_at IS NOT NULL)
  AND CASE asked.body ->> 'type'
    WHEN 'assigned' THEN EXISTS (SELECT 1 FROM issue_assignees a WHERE a.issue_id = n.entity_identifier AND a.user_id = n.receiver_id)
    WHEN 'created' THEN EXISTS (SELECT 1 FROM issues i WHERE i.id = n.entity_identifier AND i.created_by = n.receiver_id)
    WHEN 'watching' THEN EXISTS (SELECT 1 FROM issue_subscribers s WHERE s.issue_id = n.entity_identifier AND s.user_id = n.receiver_id)
    ELSE TRUE END
