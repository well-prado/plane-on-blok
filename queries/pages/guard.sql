-- One row when the page is there and the caller can see it: what they may do with it.
SELECT p.id, p.is_locked, p.access, p.archived_at IS NOT NULL AS archived, COALESCE(p.owned_by = :user::uuid, FALSE) AS is_owner,
  :role::int = 20 OR COALESCE(p.owned_by = :user::uuid, FALSE) AS may_manage
FROM pages p WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid AND can_see(p, :user::uuid)
