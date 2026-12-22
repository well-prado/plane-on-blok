INSERT INTO issue_comments AS c (id, issue_id, project_id, workspace_id, actor_id, comment_html, comment_stripped, access)
SELECT gen_random_uuid(), i.id, i.project_id, i.workspace_id, :actor::uuid, editor_images(:html), :stripped, 'EXTERNAL'
FROM board_issues i
WHERE i.anchor = :anchor AND i.id = :issue::uuid AND i.is_comments_enabled
RETURNING public_comment(c, :actor::uuid) AS comment
