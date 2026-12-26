-- Who asked for a link to choose a new password, and what the email says, in their language.
SELECT u.id, u.email, says.subject, format(says.body, u.email) AS body, says.button, says.note
FROM users u LEFT JOIN user_profiles p ON p.user_id = u.id
JOIN (VALUES
  (FALSE, 'Choose a new password for Plane', 'Someone asked for a new password for your Plane account, %s. If it was you, choose it with the button below.',
    'Choose a new password', 'The link works once, for 1 hour. If you did not ask for it, ignore this email: your password stays the same.'),
  (TRUE, 'Escolha uma nova senha para o Plane', 'Alguém pediu uma nova senha para a sua conta do Plane, %s. Se foi você, escolha a senha pelo botão abaixo.',
    'Escolher nova senha', 'O link funciona uma vez, por 1 hora. Se você não pediu, ignore este e-mail: a sua senha continua a mesma.')
) says (pt, subject, body, button, note) ON says.pt = (COALESCE(p.language, 'en') LIKE 'pt%')
WHERE u.id = :user::uuid
