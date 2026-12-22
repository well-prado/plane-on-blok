SELECT COALESCE((
  SELECT module_link_answer(l) FROM module_links l JOIN modules m ON m.id = l.module_id
  WHERE l.id::text = lower(:link) AND m.id::text = lower(:module) AND m.project_id = :project::uuid
), jsonb_build_object('id', :link::text)) AS link
