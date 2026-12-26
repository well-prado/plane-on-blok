import { type BlokCtx, getPg } from "../../../lib/plane-db/pg.ts";
import { type SignForm, cleanEmail, newSession, openSession, refuse, verifyPassword } from "../../../lib/session/session.ts";

export default async function execute(input: SignForm, ctx: BlokCtx) {
  const sql = getPg(ctx);
  const [user] = await sql`SELECT * FROM users WHERE email = ${cleanEmail(input.email)}`;
  const wrong = () => refuse(input, "invalid_credentials", "Invalid email or password.", "5065");
  if (!user || !verifyPassword(input.password ?? "", user.password_hash)) return wrong();

  // Only while the password is still the one just checked: a change made meanwhile ends the sessions it finds, and
  // must not miss this one.
  const session = newSession();
  const [saved] = await sql`
    WITH expired AS (DELETE FROM user_sessions WHERE user_id = ${user.id}::uuid AND expires_at <= NOW()),
    signed AS (
      UPDATE users SET last_login_time = NOW(), is_active = TRUE
      WHERE id = ${user.id}::uuid AND password_hash = ${user.password_hash} RETURNING id
    )
    INSERT INTO user_sessions (id, user_id, expires_at) SELECT ${session.id}::uuid, id, ${session.expiresAt}::timestamptz FROM signed
    RETURNING id`;
  return saved ? openSession(ctx, input, user, session, 200) : wrong();
}
