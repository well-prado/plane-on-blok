-- The caller's inbox, newest first: what happened to the items they made (`created`), were given (`assigned`) or
-- follow (`subscribed`), or, with `mentioned`, where they were mentioned. A guest makes no items, so `created` is empty for them.
WITH kinds AS (SELECT string_to_array(COALESCE(:type::text, ''), ',') AS asked, COALESCE(:mentioned::text, '') NOT IN ('', 'false') AS mentioned), found AS (
  SELECT n, ROW_NUMBER() OVER (ORDER BY n.created_at DESC, n.id) AS place FROM notifications n, kinds k
  WHERE n.workspace_id = :workspace::uuid AND n.receiver_id = :user::uuid AND n.entity_name = 'issue'
    AND CASE WHEN :snoozed::text = 'true' THEN n.snoozed_till IS NOT NULL ELSE n.snoozed_till IS NULL OR n.snoozed_till <= NOW() END
    AND (COALESCE(:archived::text, '') = 'true') = (n.archived_at IS NOT NULL)
    AND CASE :read::text WHEN 'true' THEN n.read_at IS NOT NULL WHEN 'false' THEN n.read_at IS NULL ELSE TRUE END
    AND k.mentioned = (n.sender LIKE '%mentioned%')
    AND (NOT k.asked && ARRAY['subscribed', 'assigned', 'created']
      OR 'created' = ANY (k.asked) AND :role::int >= 15 AND EXISTS (SELECT 1 FROM issues i WHERE i.id = n.entity_identifier AND i.created_by = n.receiver_id)
      OR 'assigned' = ANY (k.asked) AND EXISTS (SELECT 1 FROM issue_assignees a WHERE a.issue_id = n.entity_identifier AND a.user_id = n.receiver_id)
      OR 'subscribed' = ANY (k.asked) AND EXISTS (SELECT 1 FROM issue_subscribers s JOIN issues i ON i.id = s.issue_id
        WHERE s.issue_id = n.entity_identifier AND s.user_id = n.receiver_id AND i.created_by IS DISTINCT FROM n.receiver_id
        AND NOT EXISTS (SELECT 1 FROM issue_assignees a WHERE a.issue_id = i.id AND a.user_id = n.receiver_id)))
)
SELECT list_page((SELECT COALESCE(jsonb_agg(notification_answer(f.n) ORDER BY f.place), '[]') FROM found f
    WHERE f.place > c.page::bigint * c.size AND f.place <= (c.page + 1)::bigint * c.size),
  (SELECT COUNT(*) FROM found), c.size, c.page) AS page
FROM list_cursor(:cursor, :per_page, 100) c
