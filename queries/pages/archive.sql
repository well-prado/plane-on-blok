-- A page goes to the archive, and comes back, with the pages under it.
WITH RECURSIVE tree AS (
  SELECT p.id FROM pages p WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid
  UNION SELECT x.id FROM pages x JOIN tree t ON x.parent_id = t.id
)
UPDATE pages p SET archived_at = CASE WHEN :archived::boolean THEN NOW() END, updated_at = NOW(),
  parent_id = CASE WHEN p.id::text = lower(:page) AND EXISTS (SELECT 1 FROM pages x WHERE x.id = p.parent_id AND x.archived_at IS NOT NULL) THEN NULL ELSE p.parent_id END
WHERE p.id IN (SELECT id FROM tree)
RETURNING p.id, plane_time(p.archived_at) AS archived_at
