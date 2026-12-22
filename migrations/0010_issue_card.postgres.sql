-- A work item as Plane's lists and boards read it.
CREATE FUNCTION issue_card(i issues) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'id', i.id, 'name', i.name, 'sequence_id', i.sequence_id, 'sort_order', i.sort_order, 'priority', COALESCE(NULLIF(i.priority, ''), 'none'),
    'description_html', COALESCE(NULLIF(i.description_html, ''), '<p></p>'), 'description_stripped', COALESCE(i.description_stripped, ''),
    'state_id', i.state_id, 'state', i.state_id, 'state__group', (SELECT s.state_group FROM states s WHERE s.id = i.state_id),
    'project_id', i.project_id, 'project', i.project_id, 'workspace_id', i.workspace_id, 'workspace', i.workspace_id,
    'parent_id', i.parent_id, 'parent', i.parent_id, 'cycle_id', (SELECT x.cycle_id FROM cycle_issues x WHERE x.issue_id = i.id LIMIT 1),
    'estimate_point', i.estimate_point, 'start_date', i.start_date, 'target_date', i.target_date, 'is_draft', i.is_draft
  ) || jsonb_build_object(
    'completed_at', plane_time(i.completed_at), 'archived_at', plane_time(i.archived_at),
    'created_at', plane_time(i.created_at), 'updated_at', plane_time(i.updated_at), 'created_by', i.created_by, 'updated_by', i.updated_by,
    'sub_issues_count', (SELECT COUNT(*) FROM issues x WHERE x.parent_id = i.id),
    'link_count', (SELECT COUNT(*) FROM issue_links x WHERE x.issue_id = i.id),
    'attachment_count', (SELECT COUNT(*) FROM issue_attachments x WHERE x.issue_id = i.id),
    'assignee_ids', (SELECT COALESCE(jsonb_agg(x.user_id), '[]') FROM issue_assignees x WHERE x.issue_id = i.id),
    'label_ids', (SELECT COALESCE(jsonb_agg(x.label_id), '[]') FROM issue_labels x WHERE x.issue_id = i.id),
    'module_ids', (SELECT COALESCE(jsonb_agg(x.module_id), '[]') FROM module_issues x WHERE x.issue_id = i.id)
  )
$$;
