-- Always one row: the file, or only the id asked for when the work item has no such one.
SELECT COALESCE((
  SELECT to_jsonb(a) || jsonb_build_object('created_at', plane_time(a.created_at))
  FROM issue_attachments a WHERE a.id::text = lower(:attachment) AND a.issue_id::text = lower(:issue) AND a.project_id = :project::uuid
), jsonb_build_object('id', :attachment::text)) AS attachment
