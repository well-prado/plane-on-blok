-- Anyone with a board's link reads the files its issues and public comments embed, and no other.
SELECT a.id FROM file_assets a
WHERE a.id::text = lower(:asset) AND NOT a.is_deleted
  AND (EXISTS (SELECT 1 FROM board_issues i WHERE i.anchor = :anchor AND strpos(i.description_html, a.id::text) > 0)
    OR EXISTS (SELECT 1 FROM board_comments c WHERE c.anchor = :anchor AND strpos(c.comment_html, a.id::text) > 0))
