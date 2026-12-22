-- `view` current asks for the running ones only.
SELECT COALESCE(jsonb_agg(cycle_answer(c, :user::uuid) ORDER BY is_favorite(:user::uuid, 'cycle', c.id) DESC, c.created_at DESC), '[]') AS cycles
FROM cycles c WHERE c.project_id = :project::uuid AND c.archived_at IS NULL
  AND (:view::text IS DISTINCT FROM 'current' OR today() BETWEEN plane_day(c.start_date) AND plane_day(c.end_date))
