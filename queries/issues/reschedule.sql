-- Moves the project's work items `updates` names ([{id, start_date?, target_date?}]); a date it leaves out stays.
UPDATE issues i SET
  start_date = CASE WHEN u.item ? 'start_date' THEN u.item ->> 'start_date' ELSE i.start_date END,
  target_date = CASE WHEN u.item ? 'target_date' THEN u.item ->> 'target_date' ELSE i.target_date END,
  updated_by = :user::uuid, updated_at = NOW()
FROM jsonb_array_elements(CASE WHEN jsonb_typeof(:body::jsonb -> 'updates') = 'array' THEN :body::jsonb -> 'updates' ELSE '[]' END) AS u (item)
WHERE i.id::text = lower(u.item ->> 'id') AND i.project_id = :project::uuid
