-- The project's work items named in `ids`, separated by commas.
SELECT COALESCE(jsonb_agg(issue_card(i) ORDER BY i.created_at DESC), '[]') AS issues
FROM issues i
WHERE i.project_id = :project::uuid AND i.id::text = ANY (regexp_split_to_array(lower(COALESCE(:ids::text, '')), '\s*,\s*')) AND NOT i.is_draft AND may_see_issue(i, :user::uuid)
