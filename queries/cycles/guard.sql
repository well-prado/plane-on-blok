-- One row when the cycle is there: why `action` (edit, add, archive) cannot be done to it, or null, and whether the caller may delete it.
SELECT c.id, CASE
  WHEN :action = 'edit' AND c.archived_at IS NOT NULL THEN 'Archived cycle cannot be updated'
  WHEN :action = 'edit' AND cycle_ended(c) AND NOT :body::jsonb ? 'sort_order' THEN 'The Cycle has already been completed so it cannot be edited'
  WHEN :action = 'edit' AND edited_day(:body::jsonb, 'start_date', c.start_date) > edited_day(:body::jsonb, 'end_date', c.end_date) THEN 'Start date cannot exceed end date'
  WHEN :action = 'add' AND cycle_ended(c) THEN 'The Cycle has already been completed so no new issues can be added'
  WHEN :action = 'archive' AND NOT cycle_ended(c) THEN 'Only completed cycles can be archived'
END AS problem, :role::int = 20 OR COALESCE(c.created_by = :user::uuid, FALSE) AS may_delete
FROM cycles c WHERE c.id::text = lower(:cycle) AND c.project_id = :project::uuid
