-- What an answer to an intake item names; a field it leaves out stays. By the item's id or its work item's.
UPDATE intake_issues n SET status = COALESCE((new.body ->> 'status')::int, n.status),
  snoozed_till = CASE WHEN new.body ? 'snoozed_till' THEN (new.body ->> 'snoozed_till')::timestamptz ELSE n.snoozed_till END,
  duplicate_to = CASE WHEN new.body ? 'duplicate_to' THEN (new.body ->> 'duplicate_to')::uuid ELSE n.duplicate_to END,
  source = COALESCE(NULLIF(new.body ->> 'source', ''), n.source), updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE n.id = :item::uuid AND (:role::int > 15)
