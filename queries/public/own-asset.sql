-- How many of `assets` are files this person sent to the comments of a board; no row when none is.
SELECT COUNT(*) AS found FROM file_assets a JOIN deploy_boards b ON b.project_id = a.project_id
WHERE b.anchor = :anchor AND a.user_id = :user::uuid AND a.entity_type = 'COMMENT_DESCRIPTION' AND a.is_uploaded AND NOT a.is_deleted
  AND a.id::text IN (SELECT lower(jsonb_array_elements_text(:assets::jsonb)))
HAVING COUNT(*) > 0
