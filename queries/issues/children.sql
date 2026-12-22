SELECT (SELECT COALESCE(jsonb_agg(issue_card(x) || jsonb_build_object('state__group', s.state_group, 'state_group', s.state_group) ORDER BY x.sort_order, x.sequence_id DESC), '[]')
    FROM issues x JOIN states s ON s.id = x.state_id WHERE x.parent_id = i.id AND x.archived_at IS NULL AND NOT x.is_draft) AS sub_issues,
  (SELECT COALESCE(jsonb_object_agg(g.state_group, g.ids), '{}') FROM (
    SELECT s.state_group, jsonb_agg(x.id) AS ids FROM issues x JOIN states s ON s.id = x.state_id WHERE x.parent_id = i.id AND x.archived_at IS NULL AND NOT x.is_draft GROUP BY s.state_group) g) AS state_distribution
FROM issues i WHERE i.id::text = lower(:issue) AND i.project_id = :project::uuid
