-- An invitation still open, and what its email says, in the language of whoever invites.
SELECT i.id, i.email, i.token, i.workspace_id, w.slug, format(says.subject, who.name, w.name) AS subject,
  format(says.body, who.name, w.name, i.email) AS body, says.button, says.note
FROM workspace_invites i JOIN workspaces w ON w.id = i.workspace_id
LEFT JOIN users u ON u.id = i.invited_by LEFT JOIN user_profiles p ON p.user_id = u.id
CROSS JOIN LATERAL (SELECT COALESCE(NULLIF(u.display_name, ''), u.email, 'Plane') AS name) who
JOIN (VALUES
  (FALSE, '%s invited you to %s on Plane', '%s invited you to the workspace %s on Plane. Sign in, or create your account, with this email: %s.',
    'See the invitation', 'If you do not know who this is, ignore this email.'),
  (TRUE, '%s convidou você para %s no Plane', '%s convidou você para o workspace %s no Plane. Entre, ou crie a sua conta, com este e-mail: %s.',
    'Ver o convite', 'Se você não conhece essa pessoa, ignore este e-mail.')
) says (pt, subject, body, button, note) ON says.pt = (COALESCE(p.language, 'en') LIKE 'pt%')
WHERE i.id::text = :invite AND NOT i.accepted
