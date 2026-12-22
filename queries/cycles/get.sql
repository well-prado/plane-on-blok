SELECT cycle_answer(c, :user::uuid) || jsonb_build_object('sub_issues', sub_item_count(cycle_items(c.id))) AS cycle
FROM cycles c WHERE c.id::text = lower(:cycle) AND c.project_id = :project::uuid
