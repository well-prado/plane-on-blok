-- Whether an address may become the caller's (it looks like one and no account has it), and what the email with its code says.
SELECT new.email, u.id || ':' || new.email AS context, new.email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' AS valid,
  EXISTS (SELECT 1 FROM users other WHERE other.email = new.email) AS taken, says.subject, says.body, says.note
FROM users u LEFT JOIN user_profiles p ON p.user_id = u.id
CROSS JOIN (SELECT lower(btrim(COALESCE(:email::text, ''))) AS email) new
JOIN (VALUES
  (FALSE, 'Your code to confirm this email on Plane', 'Type this code in Plane to use this email in your account:',
    'The code works for 15 minutes. If you did not ask for it, ignore this email.'),
  (TRUE, 'Seu código para confirmar este e-mail no Plane', 'Digite este código no Plane para usar este e-mail na sua conta:',
    'O código funciona por 15 minutos. Se você não pediu, ignore este e-mail.')
) says (pt, subject, body, note) ON says.pt = (COALESCE(p.language, 'en') LIKE 'pt%')
WHERE u.id = :user::uuid
