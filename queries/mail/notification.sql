-- What the email about some notifications of one person on one work item says, in their language: the mention, when there
-- is one. Nothing when they read them, turned them off (Settings, Notifications: "Mentions", "Property changes"), can no
-- longer open the item, or have an address no mail reaches, as the agents' accounts do.
SELECT n.id, n.receiver_id, u.email, kind.name AS kind, format(says.subject, who.name, item.key, i.name) AS subject,
  format(says.body, who.name, item.key, i.name) || CASE WHEN said.text = '' THEN '' ELSE format(' “%s”', said.text) END AS body,
  says.button, says.note, format('/%s/browse/%s/', w.slug, item.key) AS path
FROM notifications n
JOIN users u ON u.id = n.receiver_id JOIN workspaces w ON w.id = n.workspace_id
JOIN issues i ON i.id = n.entity_identifier JOIN projects p ON p.id = i.project_id
LEFT JOIN user_profiles o ON o.user_id = u.id LEFT JOIN users a ON a.id = n.sender_id
CROSS JOIN LATERAL (SELECT p.identifier || '-' || i.sequence_id AS key) item
CROSS JOIN LATERAL (SELECT COALESCE(NULLIF(a.display_name, ''), 'Plane') AS name) who
CROSS JOIN LATERAL (SELECT CASE WHEN n.sender LIKE '%:mentioned' THEN 'mention' ELSE 'assigned' END AS name) kind
CROSS JOIN LATERAL (SELECT btrim(regexp_replace(COALESCE(n.data #>> '{issue_activity,issue_comment}', ''), '\s+', ' ', 'g')) AS whole) comment
CROSS JOIN LATERAL (SELECT CASE WHEN length(comment.whole) > 300 THEN left(comment.whole, 300) || '…' ELSE comment.whole END AS text) said
JOIN (VALUES
  ('mention', FALSE, '%1$s mentioned you in %2$s: %3$s', '%1$s mentioned you in %2$s, %3$s.', 'Open the work item',
    'To stop these emails, turn off "Mentions" in Plane, Settings, Notifications.'),
  ('mention', TRUE, '%1$s mencionou você em %2$s: %3$s', '%1$s mencionou você em %2$s, %3$s.', 'Abrir a tarefa',
    'Para não receber mais estes e-mails, desligue as menções nas suas configurações do Plane, em Notificações.'),
  ('assigned', FALSE, '%1$s assigned %2$s to you: %3$s', '%1$s assigned %2$s to you, %3$s.', 'Open the work item',
    'To stop these emails, turn off "Property changes" in Plane, Settings, Notifications.'),
  ('assigned', TRUE, '%1$s deixou %2$s com você: %3$s', '%1$s deixou %2$s com você, %3$s.', 'Abrir a tarefa',
    'Para não receber mais estes e-mails, desligue as mudanças de propriedades nas suas configurações do Plane, em Notificações.')
) says (kind, pt, subject, body, button, note) ON says.kind = kind.name AND says.pt = (COALESCE(o.language, 'en') LIKE 'pt%')
WHERE :notifications::jsonb ? n.id::text AND n.read_at IS NULL AND n.archived_at IS NULL
  AND u.is_active AND NOT u.is_bot AND u.email !~* '(@|\.)(local|localhost|invalid|test|example)$'
  AND COALESCE(o.notifications ->> CASE kind.name WHEN 'mention' THEN 'mention' ELSE 'property_change' END, 'true') = 'true'
  AND p.id IN (SELECT open_projects(n.workspace_id, u.id))
ORDER BY kind.name DESC, n.created_at DESC LIMIT 1
