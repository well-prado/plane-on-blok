-- A view of a project, or of the whole workspace when no project is given; a private one, or any for a guest, only for its owner.
SELECT view_answer(v, :user::uuid) AS view, v.is_locked, v.owned_by = :user::uuid AS is_owner
FROM issue_views v WHERE v.id::text = lower(:view) AND v.workspace_id = :workspace::uuid AND v.project_id::text IS NOT DISTINCT FROM :project::text
  AND (v.owned_by = :user::uuid OR (v.access = 1 AND :role::int > 5))
