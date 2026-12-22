-- A project's views, or the ones of the whole workspace when no project is given; a private one, or any for a guest, only for its owner.
SELECT COALESCE(jsonb_agg(view_answer(v, :user::uuid) ORDER BY v.created_at DESC), '[]') AS views FROM issue_views v
WHERE v.workspace_id = :workspace::uuid AND v.project_id::text IS NOT DISTINCT FROM :project::text
  AND (v.owned_by = :user::uuid OR (v.access = 1 AND :role::int > 5))
