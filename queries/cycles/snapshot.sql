-- Keeps the numbers of a cycle as they are before its unfinished work goes to another one.
UPDATE cycles c SET progress_snapshot = work_progress(cycle_items(c.id))
  || work_details(c.project_id, cycle_items(c.id), plane_day(c.start_date), plane_day(c.end_date))
WHERE c.id::text = lower(:cycle) AND c.project_id = :project::uuid
