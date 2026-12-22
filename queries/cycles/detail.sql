-- A cycle with who did its work, the labels of it and the burndown.
SELECT cycle_answer(c, :user::uuid) || jsonb_build_object('sub_issues', sub_item_count(cycle_items(c.id)))
  || work_details(c.project_id, cycle_items(c.id), plane_day(c.start_date), plane_day(c.end_date)) AS cycle
FROM cycles c WHERE c.id::text = lower(:cycle) AND c.project_id = :project::uuid
