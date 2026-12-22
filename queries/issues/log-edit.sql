-- One line of history per field an edit changes; run it before the edit, while the old values are there.
INSERT INTO issue_activities (id, issue_id, project_id, workspace_id, actor_id, verb, field, old_value, new_value, comment)
SELECT gen_random_uuid(), i.id, i.project_id, i.workspace_id, :user::uuid, 'updated', change.field, change.was, change.becomes, 'updated the issue'
FROM issues i, (SELECT :body::jsonb AS body) new, LATERAL (
  SELECT * FROM (VALUES ('state', i.state_id::text, :state::text), ('name', i.name, body ->> 'name'), ('priority', i.priority, NULLIF(body ->> 'priority', ''))) v (field, was, becomes)
  WHERE becomes IS NOT NULL AND becomes <> was
  UNION ALL SELECT * FROM (VALUES ('start_date', i.start_date, NULLIF(body ->> 'start_date', '')), ('target_date', i.target_date, NULLIF(body ->> 'target_date', ''))) v (field, was, becomes)
  WHERE body ? field AND becomes IS DISTINCT FROM was
  UNION ALL SELECT 'description', NULL, NULL WHERE body ->> 'description_html' <> i.description_html
  UNION ALL SELECT 'issue', NULL, i.name WHERE body ?| ARRAY['assignee_ids', 'assignees', 'label_ids', 'labels', 'parent_id', 'parent', 'estimate_point']
) change
WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
