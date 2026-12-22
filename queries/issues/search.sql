-- Work items to pick: of the project, or of the caller's whole workspace. The rest of the address says
-- what they are picked for, and leaves out the ones that could not be: a parent, a relation, a
-- sub-work item (of `issue_id`), a cycle, a module, or a date they don't have yet.
SELECT i.name, i.id, i.start_date, i.sequence_id, p.name AS project__name, p.identifier AS project__identifier, i.project_id, w.slug AS workspace__slug,
  s.name AS state__name, s.state_group AS state__group, s.color AS state__color
FROM (SELECT :query::jsonb AS q) asked, projects_of(:workspace::uuid, :user::uuid) p JOIN workspaces w ON w.id = p.workspace_id JOIN issues i ON i.project_id = p.id JOIN states s ON s.id = i.state_id
  LEFT JOIN issues mine ON mine.id::text = lower(:query::jsonb ->> 'issue_id')
WHERE i.archived_at IS NULL AND NOT i.is_draft AND s.state_group <> 'triage' AND may_see_issue(i, :user::uuid)
  AND (q ->> 'workspace_search' = 'true' OR i.project_id = :project::uuid)
  AND issue_found(i, p.identifier, COALESCE(NULLIF(q ->> 'search', ''), q ->> 'q'))
  AND (mine.id IS NULL OR i.id <> mine.id)
  AND (mine.id IS NULL OR q ->> 'parent' IS DISTINCT FROM 'true' OR (i.id IS DISTINCT FROM mine.parent_id AND i.parent_id IS DISTINCT FROM mine.id))
  AND (mine.id IS NULL OR q ->> 'sub_issue' IS DISTINCT FROM 'true' OR (i.parent_id IS NULL AND i.id IS DISTINCT FROM mine.parent_id))
  AND (mine.id IS NULL OR q ->> 'issue_relation' IS DISTINCT FROM 'true' OR NOT EXISTS (SELECT 1 FROM issue_relations r WHERE (r.issue_id, r.related_issue_id) IN ((i.id, mine.id), (mine.id, i.id))))
  AND (q ->> 'cycle' IS DISTINCT FROM 'true' OR NOT EXISTS (SELECT 1 FROM cycle_issues x WHERE x.issue_id = i.id))
  AND (COALESCE(q ->> 'module', '') = '' OR NOT EXISTS (SELECT 1 FROM module_issues x WHERE x.issue_id = i.id AND x.module_id::text = lower(q ->> 'module')))
  AND (q ->> 'target_date' IS DISTINCT FROM 'none' OR COALESCE(i.target_date, '') = '')
ORDER BY i.updated_at DESC LIMIT 100
