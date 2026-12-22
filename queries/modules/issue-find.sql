-- Always one row: the work item when it is in the module, else just the id asked for.
SELECT COALESCE((
  SELECT issue_row(i) FROM module_issues x JOIN issues i ON i.id = x.issue_id
  WHERE x.module_id::text = lower(:module) AND i.id::text = lower(:issue) AND i.project_id = :project::uuid
), jsonb_build_object('issue_id', :issue::text)) AS issue
