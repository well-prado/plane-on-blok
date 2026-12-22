SELECT public_issue(i) || jsonb_build_object('description_html', i.description_html) AS issue
FROM board_issues i
WHERE i.anchor = :anchor AND i.id = :issue::uuid
