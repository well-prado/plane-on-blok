-- A module with its links, who did its work, the labels of it and the burndown.
SELECT module_answer(m, :user::uuid) || work_details(m.project_id, module_items(m.id), plane_day(m.start_date), plane_day(m.target_date)) || jsonb_build_object(
  'sub_issues', sub_item_count(module_items(m.id)),
  'link_module', (SELECT COALESCE(jsonb_agg(module_link_answer(l) ORDER BY l.created_at DESC), '[]') FROM module_links l WHERE l.module_id = m.id)) AS module
FROM modules m WHERE m.id::text = lower(:module) AND m.project_id = :project::uuid
