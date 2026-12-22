-- The work items `sub_issue_ids` names, as they are now.
SELECT COALESCE(jsonb_agg(issue_card(x) || jsonb_build_object('state__group', s.state_group, 'state_group', s.state_group) ORDER BY x.sort_order), '[]') AS sub_issues,
  (SELECT COALESCE(jsonb_object_agg(g.state_group, g.ids), '{}') FROM (SELECT s.state_group, jsonb_agg(y.id) AS ids FROM issues y JOIN states s ON s.id = y.state_id
    WHERE y.workspace_id = :workspace::uuid AND :body::jsonb -> 'sub_issue_ids' ? y.id::text GROUP BY s.state_group) g) AS state_distribution
FROM issues x JOIN states s ON s.id = x.state_id
WHERE x.workspace_id = :workspace::uuid AND :body::jsonb -> 'sub_issue_ids' ? x.id::text
