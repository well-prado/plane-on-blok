-- A person deletes, or takes back, a file they sent to a board's comments.
UPDATE file_assets a SET is_deleted = :deleted::boolean
FROM deploy_boards b
WHERE b.anchor = :anchor AND b.project_id = a.project_id AND a.user_id = :user::uuid AND a.entity_type = 'COMMENT_DESCRIPTION'
  AND a.id::text = lower(:asset)
