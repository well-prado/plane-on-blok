-- Always one row: the work item when it is in the cycle, else just the ids asked for.
SELECT COALESCE((
  SELECT issue_row(i) FROM cycle_issues x JOIN issues i ON i.id = x.issue_id
  WHERE x.cycle_id::text = lower(:cycle) AND i.id::text = lower(:issue) AND i.project_id = :project::uuid
), jsonb_build_object('cycle_id', :cycle::text, 'issue_id', :issue::text)) AS issue
