-- `which` is archived for those alone, live for the others, and nothing for all: the web app sorts them into its tabs. A guest sees their own.
SELECT COALESCE(jsonb_agg(page_answer(p, :user::uuid) ORDER BY is_favorite(:user::uuid, 'page', p.id) DESC, p.created_at DESC), '[]') AS pages FROM pages p
WHERE p.project_id = :project::uuid AND can_see(p, :user::uuid) AND (:role::int > 5 OR p.owned_by = :user::uuid)
  AND (:which::text IS NULL OR (p.archived_at IS NOT NULL) = (:which::text = 'archived'))
