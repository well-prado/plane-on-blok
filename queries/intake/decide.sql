UPDATE intake_issues n SET status = (new.body ->> 'status')::int, snoozed_till = (new.body ->> 'snoozed_till')::timestamptz,
  duplicate_to = (new.body ->> 'duplicate_to')::uuid, updated_at = NOW()
FROM (SELECT :body::jsonb AS body) new
WHERE n.id::text = lower(:item) AND n.project_id = :project::uuid
RETURNING n.id, row_answer(to_jsonb(n)) AS item
