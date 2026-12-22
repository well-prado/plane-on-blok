-- The board that takes a file for a comment: one that takes comments, and when the comment exists already
-- (`comment`, its id, or empty for one still being written) only from who wrote it.
SELECT b.workspace_id, b.project_id FROM deploy_boards b
WHERE b.anchor = :anchor AND b.is_comments_enabled
  AND (COALESCE(:comment::text, '') = '' OR EXISTS (SELECT 1 FROM board_comments c WHERE c.anchor = b.anchor AND c.id::text = lower(:comment::text) AND c.actor_id = :user::uuid))
