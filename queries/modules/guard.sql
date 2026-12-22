-- One row when the module is there: whether it can be archived, and whether the caller may delete it.
SELECT m.id, m.status IN ('completed', 'cancelled') AS closed, :role::int = 20 OR COALESCE(m.created_by = :user::uuid, FALSE) AS may_delete
FROM modules m WHERE m.id::text = lower(:module) AND m.project_id = :project::uuid
